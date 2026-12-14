"""Behavioral mirror of the V4 register operations, not an RTL simulator."""
import random
M = (1 << 32) - 1
OPS = (0, 8, 1, 9, 2, 10, 3, 4, 5, 6, 7)

def model(cmd, a, b):
    hi, lo, operand = a, 0, b
    carry, basic_c, overflow, divzero, shift, cycles = 0, 0, 0, 0, 0, 0
    def bitpass(sub, delayed=False, op=None):
        nonlocal hi, operand, carry, shift, cycles
        for i in range(32):
            old = hi & 1
            x = shift if delayed else old
            y = operand & 1
            ym = y ^ sub
            sm = x ^ ym ^ carry
            co = (x & ym) | ((x ^ ym) & carry)
            r = {2:x&y, 3:x|y, 4:x^y, 5:1^x, 6:shift}.get(op,sm)
            hi = (r << 31) | (hi >> 1)
            operand = (y << 31) | (operand >> 1)
            shift,carry = old,co
            cycles += 1
        return x,y,r,old
    if cmd == 10:
        hi,lo,operand=0,b,a
        for _ in range(32):
            cycles+=1;carry=0
            if lo&1: bitpass(0)
            lo=((hi&1)<<31)|(lo>>1)
            hi=(carry<<31)|(hi>>1)
            cycles+=1
        result,aux,basic_c=lo,hi,int(bool(hi))
    elif cmd == 9:
        hi,lo,operand=0,a,b
        if b==0:
            hi,lo,divzero=a,M,1
        else:
            for _ in range(32):
                shift=lo>>31;lo=(lo<<1)&M;carry=1;cycles+=1
                bitpass(1,True)
                if carry: lo|=1
                else:
                    carry=0;bitpass(0)
        result,aux=lo,hi
    elif cmd==7:
        result,aux,basic_c=a>>1,0,a&1;cycles=1
    else:
        carry=int(cmd in (1,8))
        x,y,r,old=bitpass(int(cmd==1),op=cmd&7)
        result,aux=hi,0
        if cmd in (0,8,1):
            basic_c=carry^(cmd==1)
            overflow=(x^r)&((x^y) if cmd==1 else (1^(x^y)))
        elif cmd==6: basic_c=old
    status=(basic_c<<4)|((result==0)<<3)|((result>>31)<<2)|(overflow<<1)|divzero
    return (status,result,aux),cycles

def reference(cmd,a,b):
    aux=c=o=d=0
    if cmd in (0,8):
        n=a+b+(cmd==8);r=n&M;c=n>>32;o=int(bool(~(a^b)&(a^r)&(1<<31)))
    elif cmd==1:
        r=(a-b)&M;c=int(a<b);o=int(bool((a^b)&(a^r)&(1<<31)))
    elif cmd==9:
        if b:r,aux=divmod(a,b)
        else:r,aux,d=M,a,1
    elif cmd==10:
        n=a*b;r=n&M;aux=n>>32;c=int(bool(aux))
    elif cmd==2:r=a&b
    elif cmd==3:r=a|b
    elif cmd==4:r=a^b
    elif cmd==5:r=(~a)&M
    elif cmd==6:r=(a<<1)&M;c=a>>31
    else:r=a>>1;c=a&1
    return (c<<4)|((r==0)<<3)|((r>>31)<<2)|(o<<1)|d,r,aux

if __name__=='__main__':
    rng=random.Random(47910)
    vals=[0,1,2,3,127,255,256,65535,65536,0x7fffffff,0x80000000,0xfffffffe,M]
    pairs=[(a,b) for a in vals for b in vals]
    pairs += [(rng.getrandbits(32),rng.getrandbits(32)) for _ in range(1000)]
    peak={cmd:0 for cmd in OPS}
    for a,b in pairs:
        for cmd in OPS:
            got,n=model(cmd,a,b)
            assert got==reference(cmd,a,b),(cmd,a,b,got,reference(cmd,a,b))
            peak[cmd]=max(peak[cmd],n)
    print(f'Behavioral checks: {len(pairs)*len(OPS)} passed; {len(pairs)} operand pairs')
    print('Peak processing cycles:', {hex(k):v for k,v in peak.items()})
