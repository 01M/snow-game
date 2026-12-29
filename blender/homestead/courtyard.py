"""Courtyard details for the existing DayWorkshop and Thaw.Supplies.

blender -b --factory-startup --python-exit-code 1 -P blender/homestead/courtyard.py -- OUTPUT [proof [day.glb [shop.psv]]]

Bake in studs. The mesh origins are at their local AABB centers. Trees and
Toboggan are separate templates. All remaining parts use House world positions.
"""
import json
from math import atan2, cos, degrees, pi, sin, tau
from pathlib import Path
from random import Random
import struct
import sys

import bmesh
import bpy
from mathutils import Vector
import numpy as np

assert bpy.app.background
sys.dont_write_bytecode = True
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here),str(here.parent)]
import modellib as lib
from modellib import R,T,S,blob,box,lathe,loft
from courtyard_texture import Surface,KEYS,atlas

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(parents=True,exist_ok=True)
unit = .28
sides = (-1,1)
front = T(-19.5,41.5,1)
rng = Random(518)


def b(f,key,x,y,z,w,d,h,bevel=0):
    box(key,(w,d,h),f @ T(x,y,z),bevel)


def pin(f,key,x,y,z,r,depth,n=10):
    lathe(key,[(0,0),(r,0),(r,depth),(0,depth)],n,f @ T(x,y,z) @ R(90,'X'))


def rail(f,key,a,c,w,d):
    p,q = Vector(a),Vector(c)
    box(key,((q-p).length,d,w),f @ T(*((p+q)*.5)) @ (q-p).to_track_quat('X','Y').to_matrix().to_4x4(),0)


def panel(f,key,outline,depth):
    n = len(outline)
    pts = [(x,y,z) for y in (0,-depth) for x,z in outline]
    faces = [list(range(n)),list(range(n,2*n))]
    faces.extend((j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n))
    lib.buckets[key].add(pts,faces,f)


def cane(f,key,path,widths,sides):
    """Parallel-transported rings and a continuous unwrap along each branch."""
    points,faces,uv = [],[],[]
    path = [Vector(p) for p in path]
    dist = np.cumsum([0]+[(v-u).length for u,v in zip(path,path[1:])])
    dist /= dist[-1]
    for i,p in enumerate(path):
        t = (path[min(i+1,len(path)-1)]-path[max(i-1,0)]).normalized()
        if i==0:
            u = t.orthogonal().normalized()
        else:
            u = (u-t*u.dot(t)).normalized()
        v = t.cross(u)
        for j in range(sides):
            a = j*tau/sides
            points.append(p+(u*cos(a)+v*sin(a))*widths[i])
            if i:
                k,m = (i-1)*sides+j,(i-1)*sides+(j+1)%sides
                faces.append((k,m,m+sides,k+sides))
                uv.append([(x/sides,dist[r]) for x,r in ((j,i-1),(j+1,i-1),(j+1,i),(j,i))])
    for i in [0,len(path)-1]:
        faces.append(tuple(range(i*sides,(i+1)*sides)))
        uv.append([(.5+.49*cos(j*tau/sides),.5+.49*sin(j*tau/sides)) for j in range(sides)])
    lib.buckets[key].add(points,faces,f,uv)


def birch(aspen):
    r = Random(368 if aspen else 284)
    f = T(17*aspen,0,0)
    h = 25 if aspen else 28
    stem = []
    drift = (-1.48 if aspen else 1.12)
    for i in range(13):
        t = i/12
        stem.append(Vector((drift*t+.27*sin(7*t)*t,.41*sin(14*t)*t,h*t)))
    stem[0].z = -.58
    cane(f,'whitebark',stem,[.65,.45,.415,.395,.36,.308,.265,.198,.146,.101,.073,.045,.012],6)
    up = Vector((0,0,1))
    for k in range(11):
        # The low boughs extend farther horizontally. The tips break upward
        # and form several increasingly fine angular forks in different planes.
        a = 2.39*k+aspen*1.6+r.uniform(-.33,.33)
        d = Vector((cos(a),sin(a),0))
        across = up.cross(d)
        height = 2.82+k*.709
        root = stem[int(height)].lerp(stem[int(height)+1],height%1)
        span = (7-.32*k)*r.uniform(.83,1.13)*(.86 if aspen else 1)
        rise = (4.47+2*sin(.26*k))*r.uniform(.81,1.14)
        limb = [root]
        for j in range(1,6):
            t = j/5
            x = span*(.65*t+.35*sin(1.56*t))
            z = rise*(.62*t+.38*t*t)+r.uniform(-.32,.36)
            limb.append(root+d*x+up*z+across*r.uniform(-.54,.54))
        scale = 1.1-.038*k
        cane(f,'whitebark' if k<8 else 'twig',limb,
             [scale*s for s in (.214,.157,.109,.077,.049,.018)],4)
        for j in range(1,5-int(k>=8)):
            start = limb[j]
            sign = (-1)**(k+j)
            tip = (d*r.uniform(-.34,1.22)+across*sign*r.uniform(.66,2.14)+up*r.uniform(1.14,3))*(1.09-.027*k)
            middle = start+.52*tip+d*.34+up*r.uniform(-.21,.36)
            cane(f,'twig',[start,middle,start+tip],[.076*scale,.051*scale,.016],3)
            if j<=2:
                cane(f,'twig',[middle,middle+up*r.uniform(.75,1.62)+d*.54-across*sign*.46],[.036,.013],3)
        if k<4:
            snow = [p+up*s*scale for p,s in zip(limb,(.208,.163,.112,.075))]
            cane(f,'snow',snow,[.06,.117,.094,.036],3)


def blanket(f):
    # An overfold and a second thick layer drape across the ash slats.
    # Weft follows the fold. Twisted fringe hangs from both woven selvedges.
    profile = [(-.973,.713),(-.956,.862),(-.924,1.02),(-.88,1.093),(-.772,1.124),
               (-.46,1.11),(-.23,1.125),(.19,1.115),(.34,1.137),(.66,1.107),
               (.83,1.092),(.92,1.02),(.972,.84),(1.003,.632)]
    for layer in range(2):
        points,faces,uv = [],[],[]
        m = len(profile)
        n = 10
        for side in sides:
            for i,(x,z) in enumerate(profile):
                for j in range(n):
                    v = j/(n-1)
                    fold = .017*cos(25*v+5*x)+.016*sin(12*v-2*x)
                    offset = layer*.084+side*.046
                    drop = max(0,min(1,(abs(x)-.76)/.18))
                    y = .41+(v-.5)*(1.64-layer*.14)+.035*sin(6*x)+.055*layer
                    dz = offset*(1-drop)+fold+.036*layer
                    points.append((x+drop*(offset+fold)*np.sign(x),y,z+dz))
        block = m*n
        def face(indices):
            faces.append(indices)
            uv.append([((idx%block//n)/(m-1),idx%n/(n-1)) for idx in indices])
        for i in range(m-1):
            for j in range(n-1):
                a = i*n+j
                face((a,a+n,a+n+1,a+1))
                face((a+block,a+1+block,a+n+1+block,a+n+block))
        edge = list(range(n))+list(range(2*n-1,block,n))+list(range(block-2,block-n-1,-1))+list(range(block-2*n,0,-n))
        for a,c in zip(edge,edge[1:]+edge[:1]):
            face((a,c,c+block,a+block))
        lib.buckets['plaid'].add(points,faces,f,uv)
    for sign in sides:
        for j in range(24):
            x,z = (-1.071,.728) if sign<0 else (1.085,.65)
            y = -.215+1.406*j/23
            length = rng.uniform(.101,.211)
            cane(f,'rope' if j%6<4 else 'red',[(x,y,z+.041),(x+.021*sign,y,z-.038),
                 (x+rng.uniform(.01,.046)*sign,y+rng.uniform(-.04,.032),z-length)],[.02,.017,.011],4)


def sled():
    f = T(8.5,-6,0)
    for sign in sides:
        # Continuous steam-bent runners. A thin steel sole follows the lower edge.
        c = sign*.725
        for key,thick,wide,offset in [('ash',.064,.074,.088),('zinc',.016,.063,.016)]:
            rings = []
            for y,z,angle in [(2.18,offset+.063,0),(2.09,offset,0),(1.93,offset,0),(-1.27,offset,0)]+[
                    (-1.27-(.822-offset)*sin(a),.822-(.822-offset)*cos(a),a)
                    for a in np.linspace(.1,1.87 if key=='ash' else 1.26,15)]:
                rings.append([(c+wide*u,y+thick*v*sin(angle),z+thick*v*cos(angle))
                              for u,v in ((-1,-1),(-1,1),(1,1),(1,-1))])
            loft(key,rings,f)
        b(f,'ash',c,-.344,.939,.116,3.376,.106,.016)
        for y in (-.632,1.313):
            rail(f,'honey',(c,y,.117),(c*.91,y-.124,.926),.129,.106)
            rail(f,'iron',(c,y,.184),(c,y+.376,.89),.043,.046)
            pin(f @ T(c,y-.13,.787) @ R(sign*90,'Z'),'iron',0,-.037,0,.039,.048,8)
        for y in (-.15,1.36):
            pin(f @ T(c,y,.931) @ R(sign*90,'Z'),'brass',0,-.052,0,.034,.019,8)
        for i in range(4):
            lathe('rope',[(0,0),(.113,0),(.116,.039),(0,.039)],10,
                  f @ T(c,-1.991,.776+.039*i) @ R(-4,'X'))
    for y in (-.751,1.189):
        b(f,'oak',0,y,.844,1.61,.184,.133,.018)
    for i in range(5):
        b(f,'ash' if i%2 else 'honey',(i-2)*.285,.374,.956,.243,2.976,.104,.015)
        for y in (-.755,1.188):
            lathe('iron',[(0,0),(.029,0),(.027,.016),(0,.016)],8,f @ T((i-2)*.285,y,1.006))
    # A loosely tied tow line between the horns, within the footprint.
    rope = [(-.73+1.46*t,-1.97-.15*sin(pi*t),.868-.697*sin(pi*t)) for t in np.linspace(0,1,16)]
    cane(f,'rope',rope,[.027]*len(rope),6)
    blanket(f)



def rose(f,r):
    pin(f,'oak',0,0,0,r,.084,24)
    pin(f,'honey',0,-.079,0,.92*r,.037,24)
    pin(f,'umber',0,-.11,0,.81*r,.029,24)
    for j in range(8):
        leaf = f @ T(0,-.135,0) @ R(45*j,'Y') @ S(r)
        # Two sloping cuts on either side of a raised ridge.
        pts = [(0,0,.12),(-.13,0,.48),(0,0,.8),(.13,0,.48),(0,-.16,.43)]
        lib.buckets['ash' if j%2 else 'honey'].add(pts,[(0,1,2,3),(0,1,4),
                (1,2,4),(2,3,4),(3,0,4)],leaf)
    pin(f,'brass',0,-.146,0,.167*r,.056,12)


def window_frames():
    for side in sides:
        yield front @ T(5.55*side,-.05,4.31), 2.01, 2.37, 'study' if side<0 else 'hearth'
        wall = front @ T(side*7.53,5,4.52) @ R(90*side,'Z')
        for j in sides:
            yield wall @ T(1.56*j,0,0), 2.22,2.35,'pantry' if j==side else 'study'


def glazing():
    # DayWorkshop has a .2205 glass face and a .263 outer sash, measured
    # from the local frame. The texture slips behind the existing mullions.
    for f,w,h,room in window_frames():
        b(f,room,0,-.233,0,w-.004,.018,h-.006)


def braid(frame,count):
    for j in range(count):
        f = frame @ T(0,0,.398*j)
        for s in sides:
            leaf = [(0,.19),(.109*s,.059),(.086*s,-.07),(0,-.186),(.049*s,-.037),(.052*s,.044)]
            panel(f,'ash' if s==1 else 'honey',leaf,.033)
        b(f @ R(45,'Y'),'brass',0,-.029,0,.047,.026,.047)


def workshop():
    for f,w,h,_ in window_frames():
        for sign in sides:
            x = sign*(w*.5+.157)
            b(f,'oak',x,-.204,0,.105,.213,h+.52)
            b(f,'ash',x,-.318,0,.057,.028,h+.33)
            b(f,'honey',0,-.349,sign*(h*.5+.251),w+.589,.044,.104)
        b(f,'cream',0,-.272,-h*.136,w,.041,.057)
        for sign in sides:
            bracket = f @ T(sign*w*.351,-.135,-h*.5-.372) @ R(sign*90,'Z')
            panel(bracket,'cedar',[(0,0),(-.301*sign,0),(-.278*sign,-.107),
                                   (-.125*sign,-.16),(-.087*sign,-.27),(0,-.31)],.124)
    for side in sides:
        # Stop the two post carvings short of the lamps and the lintel.
        for x,z,n,depth in [(7.45,2.19,11,.435),(3.83,1.951,7,.373)]:
            f = front @ T(side*x,-depth,z)
            b(f,'cedar',0,0,.199*(n-1),.424,.068,.398*n+.138,.021)
            b(f,'umber',0,-.041,.199*(n-1),.281,.045,.398*n+.064)
            braid(f @ T(0,-.061,0),n)
            for sign in sides:
                b(f,'ash',sign*.185,-.039,.199*(n-1),.032,.065,.398*n+.074)
            for t in (-.25,.398*(n-1)+.25):
                b(f,'honey',0,-.03,t,.466,.074,.083)
        cap = front @ T(0,-1.772,11.87) @ R(side*degrees(atan2(.715,1)),'Y')
        for j in range(13):
            if j==9:  # Keep both top corners of the localized sign clear.
                continue
            f = cap @ T(side*(.31+.475*j),0,-.506)
            panel(f,'honey',[(-.218,.101),(.218,.101),(.188,-.036),(.111,-.147),
                              (0,-.186),(-.111,-.147),(-.188,-.036)],.054)
            b(f @ T(0,-.061,-.054) @ R(45,'Y'),'umber',0,0,0,.097,.027,.097)
        b(cap,'ash',3.24*side,-.04,-.326,6.38,.101,.083)
        rose(front @ T(7.487*side,5,9.023) @ R(side*90,'Z'),.754)
    panel(front @ T(0,-1.88,11.524),'cedar',
          [(0,.359),(.177,.219),(.132,-.069),(0,-.328),(-.132,-.069),(-.177,.219)],.047)
    pin(front,'brass',0,-1.911,11.542,.086,.053,12)
    # Carved panel above the threshold but below the existing text sign.
    b(front,'oak',0,-.246,6.842,6.72,.184,.449,.023)
    for x in np.linspace(-3.04,3.04,13):
        f = front @ T(x,-.327,6.83) @ R(90,'Y')
        braid(f,1)
    for h in (6.613,7.055):
        b(front,'honey',0,-.358,h,6.86,.093,.067)
    rose(front @ T(0,-1.334,9.971),.564)


def tools():
    # Only the upper backs of the outer display bays are dressed. No part
    # projects in front of the shelves or the original price cards.
    for side in sides:
        f = front @ T(4.6*side,9.268,5.722)
        b(f,'board',0,0,0,3.973,.061,2.568)
        for sign in sides:
            b(f,'cedar',0,-.062,sign*1.302,4.108,.151,.108)
            b(f,'honey',1.998*sign,-.062,0,.087,.116,2.611)
        for i in range(4):
            x = (i-1.5)*.927
            post = f @ T(x,-.057,.835)
            pin(post,'iron',0,0,0,.053,.233,8)
            pin(post,'brass',0,-.22,0,.074,.056,8)
            g = f @ T(x,-.192,-.041) @ R(rng.uniform(-6,6),'Y')
            if side>0 and i==0:
                # A pair of bent steel tongs with a copper pivot.
                for sign in sides:
                    arm = g @ T(0,.031*sign,0)
                    panel(arm,'zinc',[(-.29*sign,.82),(-.11*sign,.431),(-.066*sign,.092),
                                     (.201*sign,-.717),(.274*sign,-.703),(.027*sign,.126),
                                     (-.027*sign,.41),(-.268*sign,.878)],.064)
                    lathe('red',[(0,-.954),(.068,-.932),(.068,-.52),(0,-.495)],
                          8,arm @ R(-16*sign,'Y'))
                pin(g,'brass',0,-.075,.119,.093,.041,10)
            elif side>0 and i==2:
                # Long-handled wooden mallet.
                b(g,'ash',0,0,-.11,.151,.177,1.616,.021)
                b(g,'cedar',0,0,.617,.738,.286,.37,.052)
                for sign in sides:
                    b(g,'flake',sign*.256,0,.617,.058,.302,.391)
            elif i==0:
                # Hand saw with teeth, a blued spine and shaped wooden grip.
                panel(g,'zinc',[(-.095,.881),(.119,.881),(.276,-.611),(-.208,-.611)],.081)
                for j in range(12):
                    panel(g @ T(-.099-j*.009,-.012,.82-.105*j),'iron',
                          [(.012,0),(-.062,-.045),(.012,-.087)],.052)
                b(g,'cedar',0,-.045,-.721,.652,.164,.447,.067)
                b(g,'umber',0,-.121,-.738,.384,.038,.198,.016)
            elif i==1:
                # A square and folding rule, including the dark graduation cuts.
                b(g,'ash',0,0,0,.157,.083,1.83,.013)
                b(g,'iron',.167,-.03,-.835,.612,.136,.164,.022)
                for j in range(16):
                    b(g,'umber',-.031,-.045,.753-j*.09,.088 if j%4==0 else .042,.016,.019)
            elif i==2:
                lathe('honey',[(0,-.918),(.088,-.907),(.074,.743),(0,.743)],8,g)
                lathe('red',[(0,-.931),(.105,-.921),(.096,-.327),(0,-.314)],8,g)
                b(g,'cast',0,0,.599,.671,.281,.237,.039)
                for sign in sides:
                    b(g,'zinc',.342*sign,0,.599,.114,.291,.288,.018)
            else:
                b(g,'oak',0,0,-.383,.175,.138,.812,.035)
                b(g,'brass',0,0,.011,.227,.162,.108,.019)
                b(g,'zinc',0,0,.44,.267,.112,.783,.018)
                b(g,'iron',0,-.047,.423,.06,.04,.681)
                b(g,'zinc',0,0,.837,.382,.199,.112,.023)



def stove():
    # The slab ends at Roblox Z=-19.2. Keep even the handles behind it.
    f = T(-28.854,19.738,1.62)
    b(f,'cast',0,0,.071,1.504,.862,.142,.032)
    for x in sides:
        for y in sides:
            foot = f @ T(.47*x,.237*y,.138) @ R(-9*x,'Y')
            lathe('cast',[(0,0),(.125,0),(.121,.092),(.085,.256),(.11,.351),(0,.351)],8,foot)
    hull = f @ S(1,.564,1)
    lathe('cast',[(0,.383),(.541,.383),(.657,.478),(.634,1.03),(.688,1.373),
                  (.673,2.248),(.622,2.532),(0,2.532)],24,hull)
    for h,r,key in ((.429,.693,'iron'),(.932,.659,'flake'),(1.167,.684,'iron'),
                    (2.241,.703,'iron'),(2.36,.678,'flake'),(2.509,.733,'cast')):
        lathe(key,[(0,-.046),(r-.038,-.046),(r,-.02),(r,.021),(r-.022,.05),(0,.05)],
              20,hull @ T(0,0,h))
    for y in (-.207,.207):
        b(f,'cast',-.213,y,.812,.966,.074,.062)
    # Inset fire door. Chamfered crest, air slots, hinge barrels and a thumb latch.
    door = f @ T(0,-.304,1.701)
    for key,y,w,h in [('iron',0,.492,.503),('flake',-.063,.436,.437),
                      ('cast',-.097,.4,.399),('cinder',-.118,.306,.263)]:
        panel(door @ T(0,y,0),key,[(-w,-h),(w,-h),(w,.66*h),(.72*w,.912*h),
                                    (0,h),(-.72*w,.912*h),(-w,.66*h)],.07 if key=='iron' else .043)
    for i in range(-2,3):
        b(door,'cast',i*.108,-.171,0,.044,.039,.557)
    b(door,'iron',0,-.164,-.101,.653,.034,.047)
    for h in (-.303,.264):
        lathe('flake',[(0,-.089),(.061,-.089),(.061,.089),(0,.089)],8,door @ T(-.474,-.082,h))
        pin(door,'brass',.359,-.136,h,.029,.027,8)
    b(door,'iron',.519,-.133,.034,.286,.087,.066,.014)
    pin(door,'brass',.627,-.158,.034,.066,.045)
    b(f,'cast',0,-.359,.679,.762,.108,.291,.039)
    for j in range(-2,3):
        b(f,'iron',.125*j,-.414,.681,.063,.027,.159,.01)
    # Two pipe sections, a slip collar and a pitched spark arrestor.
    pipe = f @ T(-.065,.003,0)
    lathe('cast',[(0,2.534),(.293,2.534),(.293,2.66),(.184,2.756),
                  (.171,8.833),(0,8.833)],16,pipe)
    for h in (2.712,4.986,6.298,8.773):
        lathe('flake',[(0,-.065),(.209,-.064),(.213,.045),(.176,.082),(0,.082)],
              16,pipe @ T(0,0,h))
    for j in range(4):
        b(pipe @ R(j*90,'Z'),'iron',.155,0,9.021,.047,.048,.472)
    lathe('iron',[(0,9.197),(.346,9.197),(.354,9.253),(.113,9.401),(0,9.401)],16,pipe)
    blob('snow',(.228,.22,.075),pipe @ T(0,0,9.401),.77,10,4)
    for h in (5.015,6.322):
        b(pipe,'iron',0,.234,h,.583,.269,.088)
        for x in sides:
            pin(pipe,'flake',x*.239,.116,h,.056,.044,8)


def firewood():
    f = T(-27.054,19.699,1.62)
    b(f,'oak',0,0,.08,1.929,.813,.16,.014)
    for side in sides:
        b(f,'cedar',side*.899,0,1.012,.11,.737,1.933,.018)
        for h in (.291,1.558):
            b(f,'iron',side*.898,-.017,h,.123,.774,.064)
            pin(f,'flake',side*.899,-.395,h,.036,.034,8)
    for row in range(6):
        n = 4 if row%2 else 5
        for j in range(n):
            r = rng.uniform(.148,.172)
            dx = (j-(n-1)/2)*.337
            z = .321+row*.289+rng.uniform(-.013,.013)
            p = f @ T(dx,rng.uniform(-.058,.037),z) @ R(90,'X') @ R(rng.uniform(-180,180),'Z')
            lathe('oak' if (j+row)%2 else 'umber',[(0,-.376),(r,-.376),(r,.367),
                                                    (.936*r,.382),(0,.382)],8,p)
            lathe('sawcut',[(0,.381),(.902*r,.381),(.909*r,.394),(0,.394)],9,p)
    # A little snow hangs over the exposed row, clear of the end bin.
    blob('snow',(.939,.426,.132),f @ T(0,.023,1.982),.444,15,5)
    for x in (-.583,.22):
        blob('snow',(.366,.189,.129),f @ T(x,-.236,1.929),.802,9,4)
    # The exposed side of the shed faces the arrival gate. Weathered boards
    # behind the flue and bells sit within the concrete slab's footprint.
    wall = T(-27.437,20.069,1.62)
    for i in range(9):
        cutout = .813 if i<4 else 0
        b(wall,'oak' if i in (1,4,8) else 'cedar',-.5*cutout,0,.351+.686*i,
          4.353-cutout,.092,.674,.014)
    rack = T(-27.054,19.921,6.714)
    b(rack,'honey',0,0,0,2.659,.183,.173,.023)
    for s in sides:
        b(rack,'oak',s*1.209,.074,0,.171,.324,.338,.013)
        pin(rack,'iron',s*1.209,-.1,0,.045,.042)
    for i,h in enumerate((1.09,1.391,1.26,1.053)):
        p = rack @ T((i-1.5)*.541,-.081,0) @ R(3.5*sin(4*i),'Y')
        b(p,'umber',0,-.046,-.361,.195,.051,.948)
        b(p,'oak',0,.158,-.358,.178,.055,.927)
        b(p,'oak',0,.068,.102,.193,.25,.067)
        for s in sides:
            b(p,'brass',s*.114,-.081,-.528,.041,.043,.213)
            b(p,'brass',0,-.081,-.528+s*.105,.258,.043,.033)
        b(p,'brass',0,-.098,-.465,.023,.041,.122)
        b(p,'oak',0,-.016,-.56-h*.178,.135,.064,h*.616)
        bell = p @ T(0,-.009,-h)
        lathe('brass',[(0,-.14),(.191,-.157),(.224,-.207),(.232,-.14),
                       (.172,-.036),(.135,.166),(.087,.209),(0,.214)],10,bell)
        lathe('flake',[(0,-.16),(.236,-.164),(.231,-.124),(0,-.123)],10,bell)
        lathe('iron',[(0,-.268),(.057,-.237),(.038,-.134),(0,-.112)],8,bell)


def bake(name,make,mat):
    lib.buckets.clear()
    lib.buckets.update({k:Surface(k) for k in KEYS})
    make()
    verts,faces,uvs,smooth = [],[],[],[]
    for key,data in lib.buckets.items():
        base = len(verts)
        verts.extend(data.verts)
        faces.extend([[base+i for i in face] for face in data.faces])
        uvs.extend(data.uv)
        smooth.extend([key in ('twig','whitebark','snow','plaid','rope')]*len(data.faces))
    points = np.array(verts,dtype=float)
    span = np.ptp(points,axis=0)
    center = points.min(0)+span*.5
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(((points-center)*unit).tolist(),[],faces)
    mesh.update()
    layer = mesh.uv_layers.new()
    for loop,uv in zip(layer.data,uvs,strict=True):
        loop.uv = uv
    for poly,flag in zip(mesh.polygons,smooth,strict=True):
        poly.use_smooth = flag
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    assert all(e.is_contiguous and e.is_manifold for e in bm.edges),name
    assert min(f.calc_area() for f in bm.faces)>1e-9,name
    assert bm.calc_volume(signed=True)>0,name
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    assert not mesh.validate()
    obj = bpy.data.objects.new(name,mesh)
    obj.data.materials.append(mat)
    obj.location = Vector(center)*unit
    bpy.context.scene.collection.objects.link(obj)
    return dict(center=(center[[0,2,1]]*[1,1,-1]).round(5).tolist(),
                size=span[[0,2,1]].round(5).tolist(),triangles=len(mesh.polygons))


def validate(path,info):
    data = path.read_bytes()
    magic,version,size,span,label = struct.unpack_from('<4sIII4s',data)
    assert magic==b'glTF' and version==2 and size==len(data)<18_000_000 and label==b'JSON'
    gltf = json.loads(data[20:20+span])
    assert len(gltf['meshes'])==len(gltf['nodes'])==len(info)
    assert len(gltf['images'])==3 and all('bufferView' in t for t in gltf['images'])
    mat, = gltf['materials']
    assert 'normalTexture' in mat and 'metallicRoughnessTexture' in mat['pbrMetallicRoughness']

    def read(idx,n):
        a = gltf['accessors'][idx]
        view = gltf['bufferViews'][a['bufferView']]
        dtype = {5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        assert 'byteStride' not in view
        offset = 28+span+view.get('byteOffset',0)+a.get('byteOffset',0)
        return np.frombuffer(data,dtype,n*a['count'],offset).reshape(-1,n)

    for node in gltf['nodes']:
        name = node['name']
        part = info[name]
        assert not set(node)&{'matrix','scale','rotation'}
        assert np.allclose(node['translation'],np.array(part['center'])*unit,atol=1e-5)
        prim, = gltf['meshes'][node['mesh']]['primitives']
        pos = read(prim['attributes']['POSITION'],3).astype(float)
        uv = read(prim['attributes']['TEXCOORD_0'],2)
        indices = read(prim['indices'],1).reshape(-1,3)
        assert len(indices)==part['triangles']<18_000
        assert np.allclose(np.ptp(pos,axis=0)/unit,part['size'],atol=.0001)
        assert np.allclose(pos.max(0),-pos.min(0),atol=.00001)
        assert np.isfinite(uv).all() and 0<=uv.min()<uv.max()<=1
        a,b,c = pos[indices].transpose(1,0,2)
        assert np.linalg.norm(np.cross(b-a,c-a),axis=1).min()>1e-9
        x,y,z = ((pos+node['translation'])/unit).T
        if name in ('Stove','Firewood'):
            assert x.min()>-31.2 and x.max()<-25.16 and z.min()>-31.8 and z.max()<-19.2
            assert not ((x>-26)&(y<4.14)).any()  # EndBin and its snow cap
            assert abs(y.min()-1.62)<.001
        if name=='Tools':
            assert z.max() < -50.31 and y.min()>5.19
        if name=='WorkshopTrim':
            assert not ((abs(x+19.5)<3.5)&(y<7)).any()
            assert not ((abs(x+19.5)<3.5)&(y>8.45)&(y<9.85)&(z>-40.45)).any()
    total = sum(s['triangles'] for s in info.values())
    print(info,'bytes',size,'triangles',total,flush=True)
    assert total<26000


def main():
    mat = atlas(out)
    builds = dict(WorkshopGlass=glazing,WorkshopTrim=workshop,Tools=tools,Stove=stove,
                  Firewood=firewood,Toboggan=sled,Birch=lambda:birch(False),Aspen=lambda:birch(True))
    info = {name:bake(name,make,mat) for name,make in builds.items()}
    lib.check_normals(list(bpy.context.scene.objects))
    path = out/'Courtyard.glb'
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_image_format='AUTO')
    validate(path,info)
    (out/'Courtyard.json').write_text(json.dumps(info,indent=2))
    if 'proof' in sys.argv:
        from courtyard_proof import render
        render(out,unit,sys.argv[sys.argv.index('proof')+1:])


if __name__=='__main__':
    main()
