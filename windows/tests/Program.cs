using AltGlide;
using System.Runtime.InteropServices;

int count=0;
void Check(bool ok,string label)
{
    if(!ok) throw new Exception(label);
    count++;
}
for(int i=0;i<5;i++)
    Check(new Stroke(.1+i*.2,.1).Finish()=="Button"+i,"button "+i);
var slide=new Stroke(.1,.05);
slide.Move(.5,.08);
Check(slide.Slot==2,"highlight");
slide.Move(.601,.1);
Check(slide.Slot==2,"jitter");
slide.Move(.9,.1);
Check(slide.Finish()=="Button4","selection");
slide.Move(.9,.4);
Check(slide.Finish()=="","cancel");
var left=new Stroke(.05,.06);
Check(left.Move(.05,.12)==("Brightness",-1) && left.Finish()=="","corner");
Check(new Stroke(.95,.6).Move(.94,.5)==("Volume",2),"volume");
Check(new Stroke(.5,.95).Move(.34,.95)==("Seek",-2),"rewind");
Check(new Stroke(.5,.95).Move(.57,.95)==("Seek",1),"forward");
foreach(int sign in new[]{-1,1})
{
    var circle=new Stroke(.7,.5);
    for(int i=1;i<=48;i++) {
        double a=sign*i*Math.PI/24;
        circle.Move(.5+.2*Math.Cos(a),.5+.25*Math.Sin(a));
    }
    Check(circle.Finish()=="Circle","camera");
    var shape=new Stroke(.3,.5-.15*sign);
    shape.Move(.5,.5+.15*sign);
    shape.Move(.7,.5-.15*sign);
    Check(shape.Finish()==(sign==1?"V":"Caret"),"shape");
}
Check(!RawPad.Valid(16,uint.MaxValue,2),"overflow");
Check(!RawPad.Valid(15,8,2),"truncated");
Check(RawPad.Valid(16,8,2),"batch");
if(OperatingSystem.IsWindows())
{
    // Exercise the actual registration API without a physical touch or visible window.
    nint hwnd=CreateWindowExW(0,"STATIC","",0,0,0,0,0,-3,0,0,0);
    Check(hwnd!=0,"create message-only window");
    try
    {
        var pad=new RawPad();
        Check(pad.Register(hwnd),pad.Status);
    }
    finally { DestroyWindow(hwnd); }
}
Console.WriteLine($"{count} checks passed");

[DllImport("user32",CharSet=CharSet.Unicode,ExactSpelling=true)]
static extern nint CreateWindowExW(uint exStyle,string name,string title,uint style,
    int x,int y,int width,int height,nint parent,nint menu,nint instance,nint parameter);
[DllImport("user32")]
static extern bool DestroyWindow(nint window);
