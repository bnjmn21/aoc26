"""
Reference implementation
"""

def a():
    input = "obbvb"
    waypts = "roygbv"

    pos = 0
    pos6 = 0
    for c in input:
        ci = waypts.find(c)
        pos6x = ci
        ci -= pos6
        if ci > 0:
            ci -= 6
        ci += 6
        pos += ci
        pos6 = pos6x
        print(ci, pos)

a()