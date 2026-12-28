namespace AltGlide;

internal readonly record struct Point2(double X, double Y)
{
    internal double Distance(Point2 p) => Math.Sqrt(Math.Pow(X-p.X,2)+Math.Pow(Y-p.Y,2));
}

internal sealed class Stroke
{
    enum Zone { Top, Volume, Brightness, Seek, Center }
    readonly List<Point2> points = [];
    readonly Zone side;
    Zone zone;
    double anchor;
    bool moved;
    public int Slot { get; private set; } = -1;
    static int Button(double x) => Math.Clamp((int)(5*x),0,4);

    public Stroke(double x, double y)
    {
        side = x < .18 ? Zone.Brightness : x > .82 ? Zone.Volume : Zone.Center;
        zone = y < .16 ? Zone.Top : y > .84 ? Zone.Seek : side;
        if (zone == Zone.Top) Slot = Button(x);
        points.Add(new(x,y));
        anchor = zone == Zone.Seek ? x : y;
    }

    public (string Action,int Steps) Move(double x,double y)
    {
        var start=points[0];
        double dx=Math.Abs(x-start.X), dy=Math.Abs(y-start.Y);
        if (side != Zone.Center && !moved && (zone is Zone.Top or Zone.Seek) && dy>=.025 && dy>dx)
        {
            zone=side;
            Slot=-1;
            anchor=start.Y;
        }
        if (zone == Zone.Top)
        {
            moved |= dx>.04;
            if (y>.22) Slot=-1;
            else if (Slot<0 || x<Slot*.2-.009 || x>(Slot+1)*.2+.009) Slot=Button(x);
        }
        else if (zone == Zone.Center)
        {
            if (points.Count<2048 && points[^1].Distance(new(x,y))>.01) points.Add(new(x,y));
        }
        else
        {
            bool seek=zone==Zone.Seek;
            double delta=seek ? x-anchor : anchor-y;
            double step=seek ? .09 : .045;
            double first=moved ? step : seek ? .06 : .025;
            if (Math.Abs(delta)>=first)
            {
                moved=true;
                int count=1+(int)((Math.Abs(delta)-first)/step);
                anchor+=(seek ? 1 : -1)*Math.Sign(delta)*(first+(count-1)*step);
                return (zone.ToString(),Math.Sign(delta)*count);
            }
        }
        return ("",0);
    }

    public string Finish()
    {
        if (Slot>=0) return "Button"+Slot;
        if (zone!=Zone.Center || points.Count<3) return "";
        var a=points[0]; var b=points[^1];
        double w=points.Max(p=>p.X)-points.Min(p=>p.X);
        double h=points.Max(p=>p.Y)-points.Min(p=>p.Y);
        if (Math.Min(w,h)<.22) return "";
        double area=0;
        for (int i=0;i<points.Count;i++)
        {
            var u=points[i]; var v=points[(i+1)%points.Count];
            area+=u.X*v.Y-u.Y*v.X;
        }
        if (a.Distance(b)<.16 && Math.Abs(area)>.95*w*h) return "Circle";
        if (Math.Abs(a.X-b.X)>.8*w && Math.Abs(a.Y-b.Y)<.35*h)
            foreach (var tip in new[]{points.MaxBy(p=>p.Y),points.MinBy(p=>p.Y)})
                if (Math.Abs(tip.X-(a.X+b.X)/2)<.24*w && Math.Abs(tip.Y-a.Y)>.65*h)
                    return tip.Y>a.Y ? "V" : "Caret";
        return "";
    }
}
