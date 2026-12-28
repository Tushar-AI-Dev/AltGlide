using System.Runtime.InteropServices;

namespace AltGlide;

internal sealed class RawPad
{
    [StructLayout(LayoutKind.Sequential)]
    struct Device { public ushort Page, Usage; public uint Flags; public nint Window; }
    [StructLayout(LayoutKind.Explicit, Size=72)]
    struct ValueCap
    {
        [FieldOffset(0)] public ushort Page;
        [FieldOffset(2)] public byte Id;
        [FieldOffset(6)] public ushort Link;
        [FieldOffset(12)] public byte Range;
        [FieldOffset(40)] public int Min;
        [FieldOffset(44)] public int Max;
        [FieldOffset(56)] public ushort Usage;
        [FieldOffset(58)] public ushort Last;
        public readonly bool Axis(int code) => Page==1 && Max>Min &&
            (Usage==code || (Range!=0 && Usage<=code && code<=Last));
        public readonly double Normalize(uint v) => Math.Clamp(((double)v-Min)/(Max-(double)Min),0,1);
    }
    const uint RIDEV_INPUTSINK=0x100, RIDEV_DEVNOTIFY=0x2000;
    [DllImport("user32",SetLastError=true)] static extern bool RegisterRawInputDevices(ref Device device,uint count,int size);
    [DllImport("user32")] static extern uint GetRawInputData(nint h,uint command,[Out] byte[]? data,ref uint size,uint header);
    [DllImport("user32")] static extern uint GetRawInputDeviceInfoW(nint h,uint command,[Out] byte[]? data,ref uint size);
    [DllImport("hid")] static extern int HidP_GetCaps(byte[] pp,[Out] ushort[] caps);
    [DllImport("hid")] static extern int HidP_GetValueCaps(int type,[Out] ValueCap[] caps,ref ushort count,byte[] pp);
    [DllImport("hid")] static extern int HidP_GetUsageValue(int type,ushort page,ushort link,ushort usage,out uint v,byte[] pp,byte[] data,int size);
    [DllImport("hid")] static extern int HidP_GetUsages(int type,ushort page,ushort link,[Out] ushort[] list,ref uint count,byte[] pp,byte[] data,int size);
    const int Ok=0x110000;
    byte[] pp=[];
    ValueCap x,y;
    nint device;
    bool multi;
    nint fallback;
    public string Status { get; private set; } = "Waiting for touchpad input";
    [StructLayout(LayoutKind.Sequential)]
    struct Entry { public nint Handle; public uint Type; }
    [DllImport("user32")]
    static extern uint GetRawInputDeviceList([Out] Entry[]? entries,ref uint count,uint size);

    // Windows can omit hDevice for precision touchpads. Only use a unique match.
    nint Resolve(uint length,byte id)
    {
        if(fallback!=0) return fallback;
        uint n=0, stride=(uint)Marshal.SizeOf<Entry>();
        if(GetRawInputDeviceList(null,ref n,stride)!=0 || n==0 || n>4096) return 0;
        var entries=new Entry[n];
        uint actual=GetRawInputDeviceList(entries,ref n,stride);
        if(actual>entries.Length) return 0;
        nint match=0;
        for(int i=0;i<actual;i++)
        {
            var e=entries[i];
            if(e.Type!=2 || e.Handle==0) continue;
            var candidate=new RawPad();
            if(!candidate.Load(e.Handle) || candidate.reportLength!=length || candidate.x.Id!=id) continue;
            if(match!=0) return 0;
            match=e.Handle;
        }
        return fallback=match;
    }
    ushort reportLength;

    public bool Register(nint window)
    {
        // 0x200 is mouse/keyboard-specific. Precision touchpads reject it with ERROR_INVALID_FLAGS.
        Device d=new(){Page=13,Usage=5,Flags=RIDEV_INPUTSINK | RIDEV_DEVNOTIFY,Window=window};
        if(RegisterRawInputDevices(ref d,1,Marshal.SizeOf<Device>())) return true;
        Status=$"Input registration failed (Windows error {Marshal.GetLastPInvokeError()})";
        return false;
    }
    public void Reset() { device=0; fallback=0; multi=false; }

    bool Load(nint h)
    {
        uint size=0;
        if(GetRawInputDeviceInfoW(h,0x20000005,null,ref size)!=0 || size is 0 or >1048576) return false;
        pp=new byte[size];
        if(GetRawInputDeviceInfoW(h,0x20000005,pp,ref size)==uint.MaxValue) return false;
        ushort[] caps=new ushort[32];
        if(HidP_GetCaps(pp,caps)!=Ok || caps[24]==0) return false;
        if(caps[1]!=13 || caps[0]!=5) return false;
        reportLength=caps[2];
        ushort count=caps[24];
        var values=new ValueCap[count];
        if(HidP_GetValueCaps(0,values,ref count,pp)!=Ok) return false;
        foreach(var a in values.Where(v=>v.Axis(48) && v.Link!=0).OrderBy(v=>v.Link))
        {
            var b=values.FirstOrDefault(v=>v.Axis(49) && v.Link==a.Link && v.Id==a.Id);
            if(b.Link==0) continue;
            x=a; y=b; device=h;
            return true;
        }
        return false;
    }
    internal static bool Valid(int bytes,uint length,uint count) =>
        length>0 && count>0 && bytes>=0 && (ulong)length*count<=(ulong)bytes;

    // A negative contact count cancels the whole stroke, including any pending button.
    public void Read(nint input,Action<int,double,double> sample)
    {
        uint header=(uint)(8+2*IntPtr.Size),size=0;
        int start=(int)header+8;
        if(GetRawInputData(input,0x10000003,null,ref size,header)!=0 || size<start || size>1048576) return;
        byte[] data=new byte[size];
        if(GetRawInputData(input,0x10000003,data,ref size,header)!=data.Length || BitConverter.ToUInt32(data)!=2) return;
        nint h=(nint)BitConverter.ToInt64(data,8);
        uint len=BitConverter.ToUInt32(data,start-8), n=BitConverter.ToUInt32(data,start-4);
        if(!Valid(data.Length-start,len,n)) return;
        if(h==0) h=Resolve(len,data[start]);
        if(h==0) { Status="Cannot identify touchpad"; return; }
        if(device!=h)
        {
            sample(-1,0,0); device=0; multi=false;
            if(!Load(h)) { Status="Cannot read touchpad axes"; return; }
        }
        Decode(data,start,len,n,sample);
    }
    void Decode(byte[] data,int start,uint len,uint n,Action<int,double,double> sample)
    {
        Status="Unrecognized touchpad report";
        byte[] report=new byte[len];
        for(int i=0;i<n;i++)
        {
            Buffer.BlockCopy(data,start+i*report.Length,report,0,report.Length);
            if(x.Id!=report[0]) continue;
            bool ReadValue(ushort page,ushort link,ushort usage,out uint v) =>
                HidP_GetUsageValue(0,page,link,usage,out v,pp,report,report.Length)==Ok;
            if(!ReadValue(13,0,0x54,out uint fingers)) { Status="Contact count unavailable"; continue; }
            Status="Waiting for one finger";
            if(fingers>1) { multi=true; sample(-1,0,0); continue; }
            if(fingers==0) continue; // Hybrid continuation report
            ushort[] usages=new ushort[32];
            uint sizeList=32;
            if(HidP_GetUsages(0,13,x.Link,usages,ref sizeList,pp,report,report.Length)!=Ok)
            {
                Status="Cannot read finger contact";
                continue;
            }
            bool down=Array.IndexOf(usages,(ushort)0x42,0,(int)sizeList)>=0;
            if(!down) { Status="Touchpad detected"; sample(multi ? -1 : 0,0,0); multi=false; continue; }
            if(multi) continue;
            if(ReadValue(1,x.Link,48,out uint px) && ReadValue(1,y.Link,49,out uint py))
            {
                Status="Touchpad detected";
                sample(1,x.Normalize(px),y.Normalize(py));
            }
            else Status="Touch coordinates unavailable";
        }
    }
}
