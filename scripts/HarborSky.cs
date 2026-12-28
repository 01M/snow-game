// Offline projection for the Winter Harbor sky. Compile with .NET Framework csc, see docs/art.md.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading.Tasks;

static class HarborSky
{
    const int Width = 2720, Height = 1530, Feather = 72;
    const double Rad = Math.PI / 180;
    static readonly byte[] pixels = new byte[Width * Height * 3];
    static readonly double[] zenith = new double[3], nadir = new double[3];
    static int peakX, peakY;
    static string folder;

    static readonly double[,] balance = new double[Height,3];

    static void Load(string file)
    {
        using (var src = new Bitmap(file))
        {
            if (src.Width != Width || src.Height != Height)
                throw new ArgumentException("Expected 2720 x 1530 panorama");
            var bits = src.LockBits(new Rectangle(0, 0, Width, Height),
                ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
            for (int i = 0; i < Height; i++)
                Marshal.Copy(bits.Scan0 + i * bits.Stride, pixels, i * Width * 3, Width * 3);
            src.UnlockBits(bits);
        }
        // The silhouette already connects at the wrap. Equalize only low-frequency
        // brightness changes, keeping the rock detail on each side intact.
        for (int y = 0; y < Height; y++)
        for (int c = 0; c < 3; c++)
        for (int j = -9; j <= 9; j++)
        for (int i = 0; i < 4; i++)
        {
            int p = Math.Max(0, Math.Min(Height - 1, y + j)) * Width * 3 + c;
            balance[y,c] += (pixels[p + 3*i] - pixels[p + 3*(Width-1-i)]) * (10-Math.Abs(j)) / 800.0;
        }
        for (int x = 0; x < Width * 3; x++)
        {
            zenith[x % 3] += pixels[x] / (double)Width;
            nadir[x % 3] += pixels[pixels.Length - Width * 3 + x] / (double)Width;
        }
    }

    static double Smooth(double t)
    {
        t = Math.Min(1, Math.Max(0, t));
        return t * t * (3 - 2 * t);
    }

    // Catmull-Rom interpolation preserves narrow edges in the ridge.
    static double Cubic(double a, double b, double c, double d, double t)
    {
        return b + .5 * t * (c - a + t * (2*a - 5*b + 4*c - d + t * (3*(b-c) + d-a)));
    }

    static double Row(int p, double t)
    {
        return Cubic(pixels[p-3], pixels[p], pixels[p+3], pixels[p+6], t);
    }

    static double Sample(double x, double y, int channel)
    {
        x = Math.Min(Width - 3, Math.Max(1, x));
        y = Math.Min(Height - 3, Math.Max(1, y));
        int p = ((int)y * Width + (int)x) * 3 + channel;
        double t = x - (int)x;
        return Cubic(Row(p-Width*3,t), Row(p,t), Row(p+Width*3,t), Row(p+Width*6,t), y - (int)y);
    }

    static void Project(byte[] dst, int offset, double x, double y, double z, bool raw)
    {
        double az = Math.Atan2(x, -z);
        double el = Math.Atan2(y, Math.Sqrt(x*x + z*z)) / Rad;
        double u, v, correction = 0, fade = 0;
        if (raw)
        {
            u = Width * (.5 + az / (2 * Math.PI));
            v = Height * (.5 - el / 180);
        }
        else
        {
            // The input is a wide landscape. Preserve local aspect over the train,
            // spread the less detailed side valleys over the rear hemisphere.
            double q = az + 30.5 * Rad;
            u = peakX + Width * (q + .32 * Math.Sin(q) + .09 * Math.Sin(2*q)) / (2 * Math.PI);
            u -= Width * Math.Floor(u / Width);
            double high = Math.Max(0, el - 43);
            v = peakY + (19.5 - el) * 11.3 + .075 * high * high;
            fade = Smooth((el - 52) / 34) + Smooth((-el - 40) / 28);
            correction = Smooth(1 - (Width-u)/Feather) - Smooth(1 - u/Feather);
        }
        int row = Math.Max(0, Math.Min(Height - 1, (int)v));
        for (int c = 0; c < 3; c++)
        {
            double value = Sample(u, v, c);
            if (correction != 0)
            {
                value += correction * balance[row,c];
                double distance = Math.Min(u, Width-u);
                if (distance < 3)
                {
                    double seam = .5 * (Sample(1, v, c) + Sample(Width-3, v, c));
                    value = seam + (value-seam) * Smooth(distance/3);
                }
            }
            value += fade * ((el > 0 ? zenith : nadir)[c] - value);
            dst[offset + c] = (byte)Math.Max(0, Math.Min(255, value + .5));
        }
    }

    static void Save(string name, int w, int h, byte[] bytes)
    {
        using (var dst = new Bitmap(w, h, PixelFormat.Format24bppRgb))
        {
            var bits = dst.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, dst.PixelFormat);
            for (int i = 0; i < h; i++)
                Marshal.Copy(bytes, i*w*3, bits.Scan0 + i*bits.Stride, w*3);
            dst.UnlockBits(bits);
            dst.Save(Path.Combine(folder, name + ".png"), ImageFormat.Png);
        }
    }

    static void Preview(string name, double bearing, double pitch, bool raw)
    {
        const int w = 1152, h = 456;
        double a = Rad * bearing, p = Rad * pitch;
        var dst = new byte[w * h * 3];
        Parallel.For(0, h, j => {
            double v = (h - 1 - 2*j) / 1000.0;
            double y = Math.Sin(p) + v*Math.Cos(p), f = Math.Cos(p) - v*Math.Sin(p);
            for (int i = 0; i < w; i++)
            {
                double u = (2*i - w + 1) / 1000.0;
                Project(dst, (j*w+i)*3, f*Math.Sin(a)+u*Math.Cos(a), y, u*Math.Sin(a)-f*Math.Cos(a), raw);
            }
        });
        Save(name, w, h, dst);
    }

    // Compare every boundary texel by its integer 3D ray, including all eight corners.
    static readonly Dictionary<Tuple<int,int,int>,int> edges = new Dictionary<Tuple<int,int,int>,int>();
    static int matches;
    static void Edge(byte[] dst, int k, int x, int y, int z)
    {
        var key = Tuple.Create(x, y, z);
        int color = dst[k] + 256*dst[k+1] + 65536*dst[k+2], prev;
        lock (edges)
        {
            if (edges.TryGetValue(key, out prev))
            {
                if (prev != color) throw new InvalidDataException("Mismatched edge at " + key);
                matches++;
            }
            else edges.Add(key, color);
        }
    }

    static void Face(string side, int n)
    {
        var dst = new byte[n*n*3];
        int m = n - 1;
        Parallel.For(0, n, j => {
            for (int i = 0; i < n; i++)
            {
                int k = (j*n+i)*3, u = 2*i-m, v = 2*j-m, x, y = -v, z;
                // Roblox property suffixes. The face at world +X is SkyboxLf.
                switch (side)
                {
                    case "Ft": x = u;  z = -m; break;
                    case "Bk": x = -u; z = m;  break;
                    case "Lf": x = m;  z = u;  break;
                    case "Rt": x = -m; z = -u; break;
                    // Looking up/down from -Z, Studio turns the two polar faces
                    // clockwise/counterclockwise respectively. Both run from +Z to -Z.
                    case "Up": x = -v; y = m;  z = -u; break;
                    case "Dn": x = v;  y = -m; z = -u; break;
                    default: throw new ArgumentException(side);
                }
                // Match the installer yaw (-90 degrees). Pitch is set in Studio
                // to adjust the height of the ridge without resampling any PNG.
                Project(dst, k, -z, y, x, false);
                if (i == 0 || j == 0 || i == m || j == m) Edge(dst, k, x, y, z);
            }
        });
        Save("Skybox" + side, n, n, dst);
    }

    static int Main(string[] args)
    {
        if (args.Length != 5)
        {
            Console.Error.WriteLine("HarborSky panorama.jpg output size peakX peakY (size 0 for previews only)");
            return 1;
        }
        int n = int.Parse(args[2]);
        peakX = int.Parse(args[3]);
        peakY = int.Parse(args[4]);
        if (n < 0 || n > 4096 || n == 1 || peakX < 0 || peakX >= Width || peakY < 0 || peakY >= Height)
            throw new ArgumentOutOfRangeException("Invalid face size or peak");
        Load(args[0]);
        folder = Directory.CreateDirectory(args[1]).FullName;
        Preview("RawView", 0, 9, true);
        Preview("RawJoin", 180, 9, true);
        Preview("Harbor", -12, 14, false);
        double q = 0;
        for (int i = 0; i < 10; i++)
            q -= (q + .32*Math.Sin(q) + .09*Math.Sin(2*q) + 2*Math.PI*peakX/Width)
                / (1 + .32*Math.Cos(q) + .18*Math.Cos(2*q));
        Preview("Join", q/Rad - 30.5, 14, false);
        if (n == 0) return 0;
        foreach (string side in new [] { "Ft", "Bk", "Lf", "Rt", "Up", "Dn" }) Face(side, n);
        if (edges.Count != 12*(n-2) + 8 || matches != 12*(n-2) + 16)
            throw new InvalidDataException("Incomplete cubemap");
        Console.WriteLine("12 edges and 8 corners match. Equal RGB samples: " + matches);
        return 0;
    }
}
