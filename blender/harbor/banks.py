"""Slide surround fitted to the original eight collision wedges. Z up, +X downhill."""
from math import sin, cos, atan2, degrees, hypot
from modellib import buckets, R, T, box, blob

SNOW = "F4F7FF"


def height(x):
    return 13.6*max(0,min(1,(20-x)/37))**1.7


def bank():
    # A closed snow mantle. Carve out the channel in the middle for the original ice.
    ys = [-7.22,-6.7,-6.25,-5.9,-5.4,-5.05,-4.73,-4.42,-4.18,-4,-3.84,-3.66,
          -2,0,2,3.66,3.84,4,4.18,4.42,4.73,5.05,5.4,6,6.6,7.5,8,9.3,10.6,11.8,12.5,13.2]
    pts,faces = [],[]
    for i in range(55):
        x=-28+i
        for y in ys:
            d=abs(y)
            edge = 7.22 if y<0 else 13.2
            fill=max(0,min(1,(edge-d)/(edge-4.9)))
            fill = (fill*fill*(3-2*fill))**.61
            h=height(x)*max(0,min(1,(x+28)/4))
            lip=max(0,min(1,(1.6-abs(d-5.0))/1.28))
            z=h*fill+lip*(1.12+.14*cos(x*.97)+.17*sin(2*y+x*.74))
            if d<3.84 and x>=-17:
                z=h-.17
            elif d>5.1:
                z+=.2*sin(x*.53+y)+.21*cos(y*.68-x*.38)
            if x>17:
                z*=max(0,1-(x-17)/8)
            if x<-24:
                z*=max(0,(x+28)/4)
            if d>edge-.15 or x in (-28,26):
                z=-.21
            pts.append((x,y,max(-.25,z)))
    n=len(ys)
    for i in range(54):
        for j in range(n-1):
            a=i*n+j
            faces.append((a,a+n,a+n+1,a+1))
    border = list(range(0,n*54,n))+list(range(n*54,n*55-1))+list(range(n*55-1,n-1,-n))+list(range(n-1,0,-1))
    center = len(pts)
    pts.append((0,0,-1.25))
    faces.extend((j,i,center) for i,j in zip(border,border[1:]+border[:1]))
    buckets[SNOW].add(pts,faces)


def piste():
    # Two short runs of pegged timber fences, amber retroreflector strips.
    for side in (-1,1):
        xs=[-16,-11,-6,-1,4,9,14,19]
        for x in xs:
            y=side*4.86
            z=height(x)
            box("764B34",(.35,.38,3.1),T(x,y,z+1.32),.036)
            box("434047",(.4,.42,.29),T(x,y,z+2.72),.024)
            box("D59651",(.397,.425,.145),T(x,y,z+2.39),.015)
            blob(SNOW,(.31,.32,.16),T(x,y,z+2.89),.59,8,4)
        for a,b in zip(xs,xs[1:]):
            dz=height(b)-height(a)
            m=T((a+b)/2,side*4.86,(height(a)+height(b))/2+2.1)@R(-degrees(atan2(dz,b-a)),'Y')
            box("8A5939",(hypot(b-a,dz),.22,.28),m,0)
            blob(SNOW,(hypot(b-a,dz)*.5,.147,.079),m@T(0,0,.14),.44,8,4)
