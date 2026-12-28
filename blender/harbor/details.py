"""Parts fitted to the long six-wheel plows. Snowy fold and conifer line for the far bank."""
from math import cos, sin, tau
from random import Random
from modellib import R, T, S, blob, box, lathe, loft, tube
from mathutils import Vector

IRON, ZINC, RUBBER, LENS = '404851','9DA5A4','282D36','728591'
SNOW, SHADE = 'F4F7FF','DCE7F1'


def rack():
    # Mount directly to the rear of the cab. The original, inset route print remains clear.
    box(IRON,(7.39,.74,3.8),T(0,6.52,8.7),.12,2)
    box(RUBBER,(7.07,.15,3.53),T(0,6.074,8.7),.044)
    box(IRON,(7.78,1.22,.16),T(0,6.4,10.54),.05)
    for s in (-1,1):
        for x in (2.2,3.51):
            box(ZINC,(.17,.73,.11),T(s*x,6.5,6.74),.03)
        box(IRON,(.23,.81,4.2),T(s*3.79,6.6,8.59),.047)
        box(IRON,(.19,.25,1.66),T(s*1.52,6.58,11.38),.03)
        for z in (7.18,10.02):
            lathe(ZINC,[(0,0),(.09,0),(.09,.06),(0,.06)],6,T(3.55*s,6.125,z)@R(90,'X'))
        # Guard rails and side mirrors picked out against the snow.
        tube(IRON,[Vector((s*x,y,z)) for x,y,z in
             [(5.38,14.1,10.24),(6.79,13.43,10.24),(7.19,13.05,9.98),(7.19,13.05,7.44),(5.5,13.9,7.04)]],.088,8)
        m=T(s*6.92,13.01,8.74)@R(-s*15,'Z')
        box(RUBBER,(1.02,.37,2.44),m,.16,2)
        box(LENS,(.83,.07,2.24),m@T(0,-.18,0),.033)
        box(IRON,(.97,.1,.1),m@T(0,-.2,-.55),.025)
        # A pressed lockbox with clips, boot scuffs and a rubber edge under the display.
        x=s*3
        box('505761',(5.88,.41,1.26),T(x,5.98,3.57),.085,2)
        box('68727B',(5.73,.11,1.12),T(x,5.75,3.56),.05)
        for u in (-2.28,2.28):
            box(ZINC,(.25,.13,.43),T(x+u,5.66,3.77),.04)
            box(IRON,(.14,.11,.21),T(x+u,5.61,3.8),.025)
        box(RUBBER,(1.25,.12,.33),T(x,5.65,3.49),.04)
        box(ZINC,(.99,.14,.12),T(x,5.56,3.53),.025)
        for k in (-5.58,-.26,4.95):
            box(ZINC,(.11,.6,.84),T(s*6.01,k,3.72),.04)
            for z in (3.45,3.99):
                lathe(IRON,[(0,0),(.087,0),(.087,.06),(0,.06)],6,T(s*5.96,k,z)@R(-90*s,'Y'))
        for y in (8,11,14):
            box(IRON,(.18,.15,2.67),T(s*5.61,y,8.93),.03)
        box(IRON,(.24,6.42,.16),T(s*5.59,11.3,10.49),.035)
        box(IRON,(.21,6.42,.16),T(s*5.59,11.3,7.42),.035)
        box('BA9159',(.11,6.77,.16),T(s*5.65,11.28,6.31),.015)
        # Narrow snow patches, like a cab that has just been brushed off.
        blob(SNOW,(2.3,1.59,.22),T(s*2.35,13.24,11.21),.6,14,6)
        blob(SHADE,(.68,.22,.11),T(s*3.06,6.29,10.68),.69,10,5)
    blob(SNOW,(3.75,2.01,.31),T(.14,18.16,7.25),.59,16,6)
    box(IRON,(12.16,.65,.16),T(0,5.99,4.28),.035)


def fold():
    # Low, asymmetric hills with a gently scalloped waterline.
    rings=[]
    for r,h in [(1,-.28),(1,0),(.93,.18),(.74,.49),(.55,.79),(.33,.93),(.18,.98),(.055,1)]:
        row=[]
        for i in range(32):
            a=tau*i/32
            fr=r*(1+.099*sin(3*a+.8)+.072*sin(5*a+2)+.043*sin(8*a))
            row.append((50*(fr*cos(a)+.21*(1-r)), 33*fr*sin(a),23*h*(1+.031*sin(4*a+1)*r)))
        rings.append(row)
    loft('EEF5FF',rings)


def copse():
    # Lower-detail two-row silhouette, placed behind the first line of full 3D pines.
    rng=Random(72)
    for k in range(19):
        x=(k-9)*5+rng.uniform(-2,2)
        y=rng.uniform(-4,4)+(-5 if k%2 else 4)
        scale=rng.uniform(.49,1.25)
        turn=rng.uniform(0,90)
        m=T(x,y,-1.7)@R(turn,'Z')@S(scale)
        lathe('52443F',[(0,0),(.53,0),(.42,6.3),(0,6.5)],5,m)
        for i in range(4):
            radius,height,z=6.5-1.28*i,10-.56*i,3+4.4*i
            rings=[[],[],[],[]]
            for j in range(10):
                a=tau*j/10
                t=(j%2)*.24
                r=radius*(1-t)*rng.uniform(.91,1.09)
                for row,(w,d) in enumerate(((.86,-.2),(1,0),(.49,.51),(.04,1))):
                    rings[row].append((r*cos(a)*w,r*sin(a)*w,z+height*d+t*5*w))
            loft('38555B',rings,m)
            snow=[[(u*1.04,v*1.04,w+1.23) for u,v,w in ring] for ring in rings]
            loft(rng.choice(('DAE8EF','E7EFF7','DDEBF5')),snow,m)
