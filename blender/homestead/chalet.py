"""Dress the existing House Map shell in place.

Run Blender in background with -- OUTPUT [proof [day.glb]]. Dimensions use house.py's
local frame. Positive depth stands proud of a wall, looking into the yard.
The old light mesh remains visible through the upper transoms at match end.
"""
from math import atan2, degrees, pi, sin, cos
from pathlib import Path
from random import Random
import json
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

assert bpy.app.background
sys.dont_write_bytecode = True
bpy.ops.wm.read_factory_settings(use_empty=True)
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here.parent), str(here)]
import modellib as lib
from modellib import R, T, blob, box, lathe, loft
from chalet_texture import KEYS, Surface, atlas

out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(parents=True, exist_ok=True)
unit = .28
rng = Random(376)
sides = (-1,1)
front, rear = T(0,-15,0), T(0,15,0) @ R(180,'Z')
west, east = T(-25,0,0) @ R(-90,'Z'), T(25,0,0) @ R(90,'Z')
carriage, store = T(40,-15,0), T(40,15,0) @ R(180,'Z')
drive = T(52,0,0) @ R(90,'Z')
porch = T(0,-21.6,0)
bay = T(0,-17.4,0)


def b(frame, key, x, z, depth, w, h, thick, angle=0, bevel=0):
    box(key,(w,thick,h),frame @ T(x,-depth,z) @ R(angle,'Y'),bevel)


def beam(frame, key, a, c, depth, w, thick):
    x, z = (a[0]+c[0])*.5, (a[1]+c[1])*.5
    dx, dz = c[0]-a[0], c[1]-a[1]
    b(frame,key,x,z,depth,(dx*dx+dz*dz)**.5,w,thick,degrees(atan2(-dz,dx)))


def shape(frame, key, outline, d0, d1):
    n = len(outline)
    verts = [(x,-d,z) for d in (d0,d1) for x,z in outline]
    faces = [list(range(n)),list(range(n,2*n))]
    faces.extend([j,(j+1)%n,(j+1)%n+n,j+n] for j in range(n))
    lib.buckets[key].add(verts,faces,frame)


def inset(frame, x, z, depth, w, h, trim, light, thick=.13):
    for side in sides:
        b(frame,trim,x+side*w*.5,z,depth,thick,h,.102)
        b(frame,light if side < 0 else trim,x,z+side*h*.5,depth+.014,w+thick,thick,.108)


def snow(frame, x, z, depth, w, h=.24, thick=.75, n=7):
    rings = []
    for j in range(n+1):
        u = x+w*(j/n-.5)
        a = h*(.36 if j in (0,n) else rng.uniform(.65,1.14))
        t = thick*rng.uniform(.84,1.04)
        rings.append([(u,-depth+.47*t,z-.065), (u,-depth+.41*t,z+.63*a),
                      (u,-depth-.11*t,z+a), (u,-depth-.52*t,z+.36*a),
                      (u,-depth-.5*t,z-.43*a), (u,-depth-.2*t,z-.57*a)])
    loft('snow',rings,frame)


def window(frame, x, z, scene, w=5, h=4.6, shutters=True):
    f = frame @ T(x,0,z)
    frame_paint, panel = ('oak','honey') if frame in (bay,front,carriage) else ('pine','sage')
    # The stock stops reach .34, glass .16 and sash .33. Tuck the room
    # between glass and sash. The upper row is a live House_Light transom.
    head = h*.785
    if scene is not None:
        b(f,scene,0,head*.5,.193,w-.025,head,.054)
    b(f,'oak',0,head,.261,w,.171,.213)
    b(f,'cream',0,head,.374,w,.089,.057)
    b(f,'cream',0,h*.5,.337,.238,.238,.069)
    b(f,'umber',0,h+.395,.337,w+.98,.195,.44)
    b(f,'ash',0,h+.482,.459,w+1.04,.094,.314)
    b(f,'honey',0,-.485,.576,w+1.29,.136,.388)
    b(f,'umber',0,-.632,.458,w+1.08,.176,.38)
    for s in sides:
        # Stiles with dark iron straps and milled stops.
        b(f,'cedar',s*(w*.5+.323),h*.5,.289,.155,h+.76,.304)
        b(f,'edge',s*(w*.5+.25),h*.5,.431,.062,h+.65,.07)
        b(f,'cream',s*w*.239,h*.895,.261,.102,h*.21,.125)
        if not shutters:
            continue
        u = s*(w*.5+1.)
        b(f,frame_paint,u,h*.5,.257,1.165,h+.511,.179)
        b(f,panel,u,h*.5,.367,.871,h+.128,.059)
        for k in sides:
            b(f,frame_paint,u+k*.168,h*.5,.402,.039,h+.096,.036)
            at = h*.5+k*(h*.5-.342)
            b(f,'iron',u-.041*s,at,.423,1.143,.154,.106)
            b(f,'iron',u-.466*s,at,.479,.124,.345,.113)
            b(f,'brass',u+.276*s,at,.489,.095,.095,.066,45)
        b(f,frame_paint,u,h*.56,.43,.411,.411,.064,45)
        b(f,'gold',u,h*.56,.472,.213,.213,.06,45)


def casements(*, separate_lights=False):
    for x, room in ((-18,'study'),(-8,'linen'),(13,'lamplit')):
        window(bay,x,11.6,None if separate_lights else room,6.4 if x==13 else 5.)
    window(front,0,13,None if separate_lights else 'lamplit',4.2,3.8,False)
    # The left ground-floor bay sits inside the adjoining workshop.
    window(front,18,3.2,'hearth')
    for x, room in ((-18,'pantry'),(-8,'study'),(8,'dining'),(18,'linen')):
        window(rear,x,3.2,room)
    for x, room in ((-18,'lamplit'),(-6.5,'dusk'),(6.5,'hearth'),(18,'pottery')):
        window(rear,x,11.6,room)
    for s in sides:
        window(west,7*s,11.6,'hearth' if s < 0 else 'linen')
        window(west,7*s,3.2,'pottery' if s < 0 else 'dining')
        window(east,7*s,11.6,'pantry' if s < 0 else 'dusk')
        window(drive,6*s,3.6,'dusk' if s < 0 else 'pottery')
        window(store,4*s,3.6,'pottery' if s < 0 else 'pantry',4.4,4)


def ring(f, key, radius, out, thick, width, count=24):
    # Hollow moulding with a small bevel. Join the seam explicitly.
    rings = [(radius,out), (radius+width,out), (radius+width,out+thick*.61),
             (radius+.72*width,out+thick), (radius,out+thick)]
    verts = [(r*cos(2*pi*i/count),-d,r*sin(2*pi*i/count)) for r,d in rings for i in range(count)]
    faces = []
    for k in range(len(rings)):
        a = k*count
        b = ((k+1)%len(rings))*count
        for i in range(count):
            j = (i+1)%count
            faces.append([a+i,a+j,b+j,b+i])
    lib.buckets[key].add(verts,faces,f)


def rose(f, z, radius, scene):
    f = f @ T(0,0,z)
    r = radius
    # Local XY of the disk maps the whole circular painting continuously.
    lathe(scene,[(0,.322),(r,.322),(r,.39),(0,.39)],24,f @ R(90,'X'))
    ring(f,'cream',r-.047,.286,.226,.236)
    ring(f,'copper',r+.186,.306,.185,.147)
    for a in (0,90):
        b(f,'cream',0,0,.454,r*2,.149,.125,a)
    b(f,'brass',0,0,.546,.225,.225,.106,45)


def scallops(f, half, height, slope, depth):
    """Cut scallops and bored centres under the front barge boards."""
    n = round(half/.897)
    pitch = half/n
    for side in sides:
        start = 1 if f == porch else 0
        for j in range(start,n):
            u = side*pitch*(j+.475)
            frame = f @ T(u,-depth,height-abs(u)*slope) @ R(degrees(atan2(side*slope,1)),'Y')
            shape(frame,'honey',[(-.411,.13),(.411,.13),(.371,-.125),(.202,-.271),
                                  (-.202,-.271),(-.371,-.125)],-.116,.075)
            b(frame,'umber',0,-.071,.086,.144,.144,.068,45)


def verge(f, half, top, slope, depth, over, tie, gap, eye=None):
    """Deep barge boards over staggered shingles and the old queen posts."""
    e = half+over
    h = top-tie
    if f in (west,east,store):
        shape(f,'shingle',[(-h/slope,tie),(h/slope,tie),(0,top)],.009,.141)
    elif f != carriage:
        # Board widths follow the pitch. The centre joint falls under the rose.
        span = half/round(half/.784)
        shape(f,'umber',[(-half,tie),(half,tie),(0,top)],.01,.056)
        for i in range(-round(half/span),round(half/span)):
            a, c = i*span+.019, (i+1)*span-.019
            shape(f,('cedar','honey','cedar','oak')[i%4],
                  [(a,tie),(c,tie),(c,top-slope*abs(c)),(a,top-slope*abs(a))],.034,.141)
    if f not in (west,east,store):
        scallops(f,half-.524,top-1.148,slope,depth+.106)
    b(f,'oak',0,tie,.362,half*2+.24,.548,.323)
    b(f,'ash',0,tie-.213,.521,half*2+.323,.163,.19)
    b(f,'edge',0,tie+.198,.488,half*2+.25,.076,.143)
    for s in sides:
        # Splayed braces sit over the darker shingles.
        high = top-slope*gap-.47
        b(f,'oak',s*gap,(high+tie)/2,.26,.435,high-tie,.378)
        if f != carriage:
            beam(f,'honey',(s*(gap+.058),tie+.219),(s*(gap+h*.246),tie+h*.314),.346,.312,.206)
        b(f,'gold',s*gap,tie,.547,.24,.24,.088,45)
        for key, shift, width, d, thick in (
                ('umber',.65,.925,depth+.034,.353),('honey',.691,.484,depth+.225,.13),
                ('edge',.455,.107,depth+.293,.071)):
            beam(f,key,(0,top-shift),(s*e,top-shift-e*slope),d,width,thick)
        # A row of rafter ends and short shadow notches along the rake.
        n = max(3, round(half/2.7))
        for i in range(n):
            u = (i+.64)*e/n
            z = top-u*slope
            b(f,'oak',s*u,z-1.19,depth*.476,.56,.588,depth+.11)
            b(f,'honey',s*u,z-1.335,depth+.065,.56,.28,.182)
            b(f,'gold',s*u,z-.711,depth+.326,.184,.184,.069,45)
        b(f,'ash',s*(half-.41),tie-.505,.391,.68,.249,.642)
    b(f,'oak',0,top-.762,depth+.283,.661,.661,.16,45)
    b(f,'brass',0,top-.762,depth+.4,.278,.278,.104,45)
    if eye:
        rose(f,*eye)


def gables():
    verge(bay @ T(-13,0,0),10,27,.8,.8,.9,18.52,3,(22.6,1.7,'attic'))
    verge(bay @ T(13,0,0),7,24.6,.8,.8,.9,18.52,2.35,(21.2,1.15,'hearth'))
    for f in (west,east):
        verge(f,15,31,.8,2,2,19,3.45,(24.4,1.7,'attic' if f is west else 'linen'))
        # Upper-floor carved belt with an integral drip edge.
        b(f,'oak',0,9.44,.36,30.32,.758,.33)
        b(f,'ash',0,9.81,.486,30.42,.165,.328)
        for i in range(-7,8):
            b(f,'edge',1.913*i,9.447,.529,.237,.237,.074,45)
    for f in (carriage,store):
        verge(f,12,19.8,.65,1.2,1.1,11.79,2.74)
    # A recessed loft grille over the rear service wing. The front vent
    # belongs to estate/drive.py and needs no second grille.
    b(store,'shadow',0,14.389,.211,4.236,3.959,.212)
    for i in range(7):
        b(store @ T(0,-.391,12.932+i*.478) @ R(33,'X'),'cedar',0,0,0,3.94,.409,.201)
    inset(store,0,14.386,.411,4.216,3.785,'honey','ash',.216)
    b(store,'oak',0,14.322,.592,.199,3.756,.137)
    snow(store,0,16.37,.482,4.61)
    for f, z, length, d in ((rear,16.56,53.62,1.65),(drive,10.56,31.7,1.01)):
        b(f,'umber',0,z,d,length,.459,.457)
        b(f,'honey',0,z-.204,d+.19,length,.132,.249)
        n = round(length/2.27)
        for i in range(n):
            x = length*((i+.5)/n-.5)
            b(f,'cedar',x,z-.17,d*.523,.437,.511,d+.701)
            b(f,'edge',x,z-.288,d+.42,.416,.105,.19)

def spray(f, x, z, d, span, scale=1.):
    """Low boughs, rose hips and an interrupted layer of fresh snow."""
    n = max(4, round(span/.568))
    for i in range(n):
        u = x+span*((i+.5)/n-.5)
        launch = f @ T(u,-d,z)
        for j in range(3):
            tilt = (i/n-.5)*81+rng.uniform(-32,32)
            length = rng.uniform(.49,1.061)*scale
            twig = launch @ R((j-1)*44+7,'X') @ R(tilt,'Y')
            lathe(rng.choice(('needle','fir','tip' if j==1 else 'needle')),
                  [(0,-.126),(.245*scale,.103),(.082*scale,length*.65),(0,length)],5,twig)
            if j != 2:
                for sign in sides:
                    shoot = twig @ T(0,0,.229*length) @ R(sign*39,'Y')
                    lathe('tip' if j else 'needle',[(0,-.127),(.104,.051),(0,length*.64)],4,shoot)
        if i%2:
            for k in sides:
                berry = launch @ T(.104*k,-.44,.363+.104*k)
                lathe('berry',[(0,-.106),(.097,-.039),(.085,.068),(0,.107)],5,berry)
        if i%3 == 0:
            blob('snow',(.433,.322,.159),launch @ T(.031,-.029,.51*scale),.75,7,4)


def planter(f, x, z, d, w, paint='red'):
    b(f,'umber',x,z-.069,d,w-.23,.618,.632)
    b(f,paint,x,z,d+.258,w,.561,.251)
    b(f,'edge',x,z+.302,d+.064,w+.136,.122,.939)
    b(f,'cedar',x,z-.292,d+.128,w+.074,.119,.762)
    for side in sides:
        u = x+side*(w*.5-.388)
        b(f,'iron',u,z-.082,d+.399,.142,.823,.098)
        b(f,'iron',u,z-.501,d-.026,.142,.116,1.002)
        b(f,'brass',u,z+.059,d+.474,.114,.114,.059,45)
    spray(f,x,z+.28,d,w-.389)


def baluster(f, u, h, w, paint):
    # Negative tulip silhouettes between boards cut with a fret saw.
    right = [(w*.445,0),(w*.445,h*.238),(w*.24,h*.336),(w*.451,h*.463),
             (w*.451,h*.596),(w*.191,h*.772),(w*.373,h*.847),(w*.373,h)]
    shape(f @ T(u,0,0),paint,right+[(-x,z) for x,z in reversed(right)],-.096,.096)


def rail(f, length, count):
    b(f,'oak',0,.225,0,length+.132,.279,.355)
    b(f,'honey',0,.335,.115,length+.152,.101,.174)
    b(f,'oak',0,2.099,0,length+.312,.246,.409)
    b(f,'ash',0,2.237,0,length+.454,.104,.519)
    for i in range(count):
        pitch = length/count
        m = max(3,round(pitch/.819))
        for j in range(m):
            u = -length*.5+pitch*(i+(j+.5)/m)
            baluster(f @ T(0,0,.316),u,1.714,pitch/m,('cedar','honey','cedar','ash')[j%4])
    snow(f,0,2.316,0,length+.442,.218,.597,max(4,round(length*.88)))


def gallery(f, x, floor, length, d, count, garden=False):
    f = f @ T(x,0,floor)
    walk = f @ T(0,-d,0)
    b(f,'umber',0,-.27,d*.5,length+.456,.487,d+.672)
    b(walk,'honey',0,-.186,.27,length+.524,.347,.169)
    b(walk,'edge',0,-.06,.336,length+.63,.118,.187)
    b(walk,'oak',0,-.45,.296,length+.522,.131,.259)
    b(f,'snow',0,.046,d*.52,length+.362,.16,d-.227)
    rail(walk,length,count)
    for side in sides:
        rail(walk @ T(side*length*.5,d*.5,0) @ R(side*90,'Z'),d,1)
    for j in range(count+1):
        u = length*(j/count-.5)
        # The end grain of each joist keys into a corbel, under each newel.
        b(f,'cedar',u,-.587,d*.5,.438,.517,d+1.153)
        b(walk,'oak',u,-.713,.578,.477,.254,.117)
        b(walk,'brass',u,-.548,.652,.139,.139,.062,45)
        b(walk,'oak',u,1.16,0,.395,2.569,.449)
        b(walk,'honey',u,1.078,.206,.211,1.561,.083)
        b(walk,'gold',u,1.153,.28,.199,.199,.073,45)
        b(walk,'cedar',u,2.348,0,.563,.258,.59)
        blob('snow',(.336,.362,.158),walk @ T(u,0,2.506),.608,7,4)
        if abs(u+x) > (4.31 if garden else 11.98):
            bracket = f @ T(u,0,0) @ R(90,'Z')
            beam(bracket,'oak',(-.141,-1.855),(-d+.324,-.553),0,.329,.298)
            b(f,'oak',u,-1.127,.271,.492,1.942,.638)
            b(f,'ash',u,-1.937,.301,.556,.156,.755)
    if garden:
        for u in (-9.818,9.818):
            planter(walk,u,1.26,.562,4.861)
    else:
        planter(walk,0,1.222,.598,4.3)


def galleries():
    # Leave the sloping rear roof of DayWorkshop clear west of X -11.08.
    gallery(bay,-8.30,10.933,4.606,1.842,1)
    gallery(bay,13,10.873,10.633,2.148,2)
    # The rear gallery spans the projecting canopy below.
    gallery(rear,0,11.039,39.376,3.341,6,True)


def lantern(f, x, z, d):
    # Add warm stamped brass inside the live original iron cages.
    f = f @ T(x,-d,z)
    b(f,'lamp',0,0,0,.608,1.311,.61,bevel=.046)
    for s in sides:
        b(f,'brass',0,.59*s,0,.714,.087,.708)
        beam(f,'iron',(-.273,s*.571),(.279,-s*.571),.318,.052,.055)
    b(f,'iron',0,0,.341,.193,.193,.075,45)
    b(f,'brass',0,0,.399,.114,.114,.078,45)
    lathe('copper',[(0,.973),(.707,.973),(.241,1.299),(0,1.302)],4,f,pi*.25)
    lathe('brass',[(0,1.289),(.113,1.307),(.138,1.472),(0,1.542)],7,f)


def entry(f, z, main):
    f = f @ T(0,-.25,z)
    # Stay below the existing 4.2 x 1.2 transom and leave its glass live.
    b(f,'wine' if main else 'pine',0,3.184,.318,5.138,6.321,.179)
    b(f,'oak',0,6.432,.365,5.224,.158,.141)
    for u in (-1.26,-.42,.42,1.26):
        b(f,'copper',u,7.082,.376,.083,1.215,.111)
    for s in sides:
        u = 1.267*s
        paint, raised = ('red','brick') if main else ('pine','sage')
        b(f,paint,u,3.184,.424,2.487,6.224,.102)
        for h, height in ((1.396,1.688),(4.164,2.799)):
            b(f,'wine' if main else 'umber',u,h,.484,1.871,height,.081)
            pane = main and h>4
            b(f,'lamp' if pane else paint,u,h,.518,1.55,height-.314,.102,bevel=.048)
            inset(f,u,h,.54,1.921,height,raised,raised,.105)
        b(f,'iron',s*.366,3.501,.558,.313,1.173,.16,bevel=.041)
        for h in (3.117,3.856):
            b(f,'brass',s*.371,h,.683,.172,.172,.246,45)
        b(f,'brass',s*.374,3.471,.791,.127,.788,.14,bevel=.031)
        for h in (1.814,5.938):
            b(f,'iron',s*2.173,h,.609,.723,.171,.136)
            b(f,'iron',s*1.815,h,.623,.221,.221,.142,45)
            b(f,'brass',s*1.949,h,.692,.102,.102,.061,45)
        # Carved diamond panel, with a dark rebate and oak casing.
        if main:
            b(f,'oak',u,4.164,.598,.136,2.589,.116)
            for h in (3.679,4.662):
                b(f,'oak',u,h,.608,1.67,.109,.106)
            for k in sides:
                beam(f,'copper',(u-.481,4.164),(u,4.164+k*.64),.634,.064,.072)
                beam(f,'copper',(u+.481,4.164),(u,4.164+k*.64),.634,.064,.072)
        else:
            b(f,raised,u,4.287,.592,.794,.794,.086,45)
            b(f,'umber',u,4.287,.637,.471,.471,.092,45)
        b(f,'brass',u,4.287,.712,.231,.231,.084,45)
        b(f,'oak',s*2.824,4.074,.289,.495,8.229,.412)
        b(f,'ash',s*2.686,4.074,.46,.115,8.214,.192)
    b(f,'oak',0,8.227,.284,6.39,.39,.542)
    b(f,'edge',0,8.049,.459,6.384,.092,.224)
    b(f,'copper',0,.195,.46,5.023,.251,.108)


def bells():
    # A small set of graduated cattle bells, hung from stitched leather loops.
    b(porch,'oak',-7.46,8.484,-.176,4.757,.274,.536)
    for u, scale, z in ((-8.754,.87,7.357),(-7.46,1.05,7.096),(-6.166,.82,7.428)):
        frame = porch @ T(u,.174,z) @ lib.S(scale)
        for s in sides:
            b(frame,'wine',s*.126,.886,0,.112,.859,.267)
            b(frame,'brass',s*.126,.795,.148,.084,.084,.062,45)
        b(frame,'copper',0,.541,0,.457,.182,.35)
        lathe('brass',[(0,-.344),(.483,-.344),(.50,-.29),(.416,-.205),
                       (.296,.353),(.192,.49),(0,.49)],10,frame)
        lathe('copper',[(0,-.269),(.469,-.269),(.446,-.198),(0,-.198)],10,frame)
        lathe('iron',[(0,-.411),(.444,-.352),(.459,-.337),(0,-.33)],10,frame)
        lathe('brass',[(0,-.611),(.113,-.539),(.074,-.416),(0,-.345)],7,frame)


def mittens():
    # Drying wool mitts above the ski rack, well behind the handrail.
    b(porch,'cedar',7.481,8.49,-.134,4.54,.231,.379)
    for u, paint, size, angle in ((6.208,'red',.81,-12),(7.536,'pine',1.03,13),(8.849,'red',.84,-9)):
        hanger = porch @ T(u,.129,8.442)
        b(hanger,'iron',0,-.151,0,.069,.43,.112)
        glove = hanger @ T(0,0,-.369) @ R(angle,'Y') @ lib.S(size)
        b(glove,'cream',0,-.079,0,.563,.279,.341,bevel=.055)
        b(glove,paint,0,-.096,.161,.516,.069,.052)
        blob(paint,(.319,.202,.51),glove @ T(0,0,-.574),.751,8,5)
        blob(paint,(.133,.13,.276),glove @ T(.333,0,-.456) @ R(-31,'Y'),.779,7,4)
        b(glove,'gold',0,-.496,.191,.171,.171,.065,45)


def entrance():
    bells()
    mittens()
    entry(front,1.4,True)
    entry(rear,1.1,False)
    lantern(rear,4.6,7.5,.5)
    for s in sides:
        lantern(front,s*3.9,7,.7)
        lantern(carriage,s*9.6,7,.5)
        # Keep the line of reward bulbs just above each handrail visible.
        planter(porch,s*7.433,3.083,.643,4.894,'pine')
        for u in (s*4.3,s*10.6):
            b(porch,'oak',u,5.429,.382,.593,5.52,.133)
            b(porch,'honey',u,5.539,.437,.316,5.136,.12)
            for z in (2.651,4.497,7.87):
                b(porch,'iron',u,z,0,.87,.158,.997)
                b(porch,'brass',u,z,.536,.113,.113,.075,45)
            b(porch,'pine',u,6.328,.514,.469,.469,.119,45)
            b(porch,'edge',u,6.328,.584,.287,.287,.101,45)
        b(porch,'cedar',s*7.457,1.935,.101,6.364,.324,.351)
        b(porch,'ash',s*7.457,1.76,.205,6.533,.123,.257)
        b(porch,'oak',s*7.464,8.797,.768,6.583,.488,.642)
        b(porch,'ash',s*7.464,8.55,1.049,6.573,.117,.245)
        # Side of the small canopy in the rear courtyard.
        b(rear,'cedar',s*3.5,5.355,3.011,.437,8.481,.462)
        b(rear,'iron',s*3.5,1.747,3.011,.526,1.267,.505)
        b(rear,'edge',s*3.5,5.36,3.244,.224,6.136,.062)
    b(rear,'oak',0,9.339,3.153,7.821,.472,.632)
    b(rear,'ash',0,9.113,3.417,7.931,.178,.282)
    b(rear,'stone',0,1.098,1.511,6.586,.124,3.178)
    b(rear,'stone',0,.551,3.009,6.407,1.052,.133)
    rose(T(0,-22.2,0),10.65,.8,'attic')
    scallops(porch,5.141,12.065,.7,1.445)
    for side in sides:
        beam(porch,'honey',(0,12.413),(side*5.643,8.475),1.516,.314,.183)
        beam(porch,'edge',(0,12.605),(side*5.668,8.661),1.582,.094,.082)
    b(porch,'oak',0,9.207,.79,10.337,.458,.468)
    b(porch,'ash',0,8.983,.932,10.512,.118,.289)
    b(porch,'oak',0,12.411,1.599,.392,.392,.183,45)
    b(porch,'gold',0,12.411,1.694,.155,.155,.115,45)
    # Frost-dusted stone risers and nosings on the two existing steps.
    for d,w,h in ((.634,22.28,1.4),(1.454,8.38,.93),(2.466,9.184,.47)):
        b(porch,'stone',0,h-.185,d,w,.296,.151)
        b(porch,'cedar',0,h-.062,d+.054,w+.051,.117,.151)


def coach():
    for s in sides:
        planter(rear,s*18,2.631,1.005,5.966,'pine')
        planter(west,s*7,2.631,1.005,5.651,'red')
        planter(drive,s*6,3.049,1.015,5.268,'pine')
    # Paint the twelve solid panels, retaining all four live vision lights.
    b(carriage,'pine',0,3.525,.589,15.955,6.749,.115)
    for row in range(3):
        z = 1.275+row*2.25
        for u in (-6,-2,2,6):
            b(carriage,'shadow',u,z,.65,3.468,1.706,.122)
            b(carriage,'sage',u,z,.698,3.198,1.402,.182,bevel=.079)
            inset(carriage,u,z,.718,3.421,1.672,'pine','sage',.136)
            for sign in sides:
                b(carriage,'pine',u+sign*.527,z,.794,.031,1.237,.043)
    for s in sides:
        b(carriage,'oak',s*8.236,4.784,.528,.593,9.44,.606)
        b(carriage,'honey',s*8.443,4.804,.818,.13,9.41,.194)
        b(carriage,'iron',s*8.265,.923,.557,.676,1.811,.695)
        b(carriage,'iron',s*.478,3.642,.781,.377,2.086,.197)
        for z in (2.891,4.079):
            b(carriage,'brass',s*.485,z,.881,.169,.169,.376,45)
        b(carriage,'iron',s*.485,3.478,1.033,.152,1.31,.181,bevel=.036)
        for z in (1.275,5.775):
            b(carriage,'iron',s*6.77,z,.85,2.445,.22,.139)
            b(carriage,'iron',s*5.585,z,.879,.276,.276,.128,45)
            b(carriage,'iron',s*7.823,z,.835,.222,.675,.188)
            for k in range(3):
                b(carriage,'brass',s*(7.487-.712*k),z,.931,.106,.106,.105,45)
    for x in (-6,-2,2,6):
        inset(carriage,x,8.025,.65,3.218,1.305,'cedar','ash',.141)
        b(carriage,'oak',x,8.025,.61,.126,1.172,.147)
    b(carriage,'oak',0,9.448,.529,17.107,.59,.639)
    b(carriage,'honey',0,9.709,.714,17.251,.218,.347)
    b(carriage,'copper',0,10.438,.628,17.93,.179,.702)
    for s in sides:
        for x in (3.621,7.976):
            b(carriage,'oak',x*s,10.014,.603,.516,.51,.934)
            b(carriage,'edge',x*s,9.873,1.035,.526,.114,.19)
    for f, length, gap in ((west,30,0),(drive,30,0),(rear,50,3.207),(store,24,0)):
        # Two uneven bonded stone courses below the lime plaster.
        for row in range(2):
            i = -length*.5
            while i < length*.5-.273:
                w = min(length*.5-i, rng.uniform(1.44,2.584))
                if gap and i < gap and i+w > -gap:
                    if i < -gap-.32:
                        w = -gap-i
                    else:
                        i = gap
                        continue
                b(f,'stone',i+w*.5,.416+.763*row,.279,w-.057,.705,.21+rng.uniform(-.05,.074))
                i += w
    chimney = T(-14,5,0)
    b(chimney,'zinc',0,34.643,0,4.329,.311,4.329)
    b(chimney,'copper',0,35.512,0,4.49,.341,4.49)
    b(chimney,'iron',0,37.145,0,2.841,.229,2.841)
    for x in sides:
        for y in sides:
            b(chimney,'iron',x*.936,37.646,y*.936,.177,1.072,.177)
    b(chimney,'copper',0,38.206,0,3.081,.241,3.081)
    blob('snow',(1.623,1.623,.224),chimney @ T(0,0,38.386),.388,12,6)


def bake(name, offset, make, material):
    lib.buckets.clear()
    lib.buckets.update({key:Surface(key) for key in KEYS})
    make()
    vertices, faces, uvs, smooth = [], [], [], []
    for key, data in lib.buckets.items():
        n = len(vertices)
        faces.extend([[n+i for i in f] for f in data.faces])
        vertices.extend(data.verts)
        uvs.extend(data.uv)
        smooth.extend([key in ('snow','needle','tip','berry')]*len(data.faces))
    points = np.array(vertices, dtype=float)
    # Face bounds conservatively exclude both entrances and the physical
    # snowmelter envelope, including the concrete plinth. The SellZone is
    # a larger invisible trigger. No dressing mesh participates in physics.
    world = points[:,[0,2,1]]*[1,1,-1]+[0,1,-67]
    bounds = [(world[f].min(axis=0),world[f].max(axis=0)) for f in faces]
    lo, hi = np.array(bounds).transpose(1,0,2)
    for minimum, maximum in (
        ((-3.51,2.43,-50.78),(3.51,8.47,-42.1)),
        ((-2.91,2.19,-85.65),(2.91,8.16,-83.21)),
        ((11.61,.91,-43.36),(22.39,14.64,-32.61))):
        assert not ((hi>minimum)&(lo<maximum)).all(axis=1).any(), (name,minimum)
    span = np.ptp(points,axis=0)
    mid = points.min(axis=0)+span*.5
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((points-mid)*unit).tolist(),[],faces)
    mesh.update()
    tex = mesh.uv_layers.new()
    for loop, uv in zip(tex.data,uvs,strict=True):
        loop.uv = uv
    for polygon, curved in zip(mesh.polygons,smooth,strict=True):
        polygon.use_smooth = curved
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges), name
    assert min(f.calc_area() for f in bm.faces) > 1e-10, name
    print(name, len(bm.faces),flush=True)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    assert not mesh.validate()
    obj = bpy.data.objects.new(name,mesh)
    obj.data.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector((offset,0,span[2]*.5))*unit
    center = mid[[0,2,1]]*[1,1,-1]+[0,1,-67]
    info = dict(center=center.round(5).tolist(),size=span[[0,2,1]].round(5).tolist(),
                triangles=len(mesh.polygons))
    return obj,info


def validate(path, info):
    raw = path.read_bytes()
    doc = json.loads(raw[20:20+struct.unpack_from('<I',raw,12)[0]])
    assert len(doc['nodes']) == len(doc['meshes']) == len(info)
    assert len(doc['materials']) == 1
    material, = doc['materials']
    assert 'normalTexture' in material
    assert 'metallicRoughnessTexture' in material['pbrMetallicRoughness']
    assert 'baseColorTexture' in material['pbrMetallicRoughness']
    assert len(doc['images']) == 3 and all('bufferView' in im for im in doc['images'])
    for node in doc['nodes']:
        assert not set(node) & {'rotation','scale','matrix'}
        spec = info[node['name']]
        prim, = doc['meshes'][node['mesh']]['primitives']
        assert {'POSITION','NORMAL','TEXCOORD_0'} <= prim['attributes'].keys()
        pos = doc['accessors'][prim['attributes']['POSITION']]
        hi, lo = np.array(pos['max']), np.array(pos['min'])
        assert np.max(abs((hi-lo)/unit-spec['size'])) < .0001
        assert np.max(abs((hi+lo)/unit)) < .0001
        assert doc['accessors'][prim['indices']]['count'] == 3*spec['triangles']
    total = sum(s['triangles'] for s in info.values())
    print('Chalet GLB', len(raw), 'bytes /',total,'triangles',flush=True)
    assert max(v['triangles'] for v in info.values()) < 18000
    assert total < 60000 and len(raw) < 18000000


def main():
    mat = atlas(out)
    package = (('Casements',casements), ('RoofJoinery',gables), ('Galleries',galleries),
               ('Porches',entrance), ('Carriage',coach))
    parts = dict(bake(name,86*(i-2),make,mat) for i,(name,make) in enumerate(package))
    lib.check_normals(list(parts))
    data = {o.name:spec for o,spec in parts.items()}
    path = out/'Chalet.glb'
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_image_format='AUTO',
                              export_texcoords=True,export_yup=True,export_materials='EXPORT')
    validate(path,data)
    (out/'Chalet.json').write_text(json.dumps(data,indent=2))
    if 'proof' in sys.argv:
        from chalet_proof import render
        render(out,parts,unit,sys.argv[sys.argv.index('proof')+1:])


if __name__ == '__main__':
    main()
