// Native calls and the few controls Windows Forms does not have: rounded buttons, check boxes and fields.
// Compiled by SortMyShots.ps1 at start (C# 5, the compiler that comes with Windows).
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public static class Win32Dwm {
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResourceEx(string file, uint flags, IntPtr reserved);
    [DllImport("uxtheme.dll", CharSet = CharSet.Unicode)] static extern int SetWindowTheme(IntPtr hWnd, string app, string ids);
    // From here, not from PowerShell: that turns $null into "", which switches the theme of the control off
    public static void Theme(IntPtr hWnd, string app) { SetWindowTheme(hWnd, app, null); }
    [DllImport("user32.dll")] static extern bool ShowScrollBar(IntPtr hWnd, int bar, bool show);
    // A list that got narrower keeps its horizontal scrollbar even when the columns fit again
    public static void HideHorizontalBar(IntPtr hWnd) { ShowScrollBar(hWnd, 0, false); }
}

// Own identity on the taskbar: the window belongs to powershell.exe, so without it Windows shows the icon and name of PowerShell
public static class UiTaskbar {
    [StructLayout(LayoutKind.Sequential, Pack = 4)] struct Key { public Guid Set; public uint Id; public Key(uint id) { Set = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"); Id = id; } }
    [StructLayout(LayoutKind.Sequential)] struct Value { public ushort Type; ushort r1, r2, r3; public IntPtr Text; IntPtr rest; }
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
        [PreserveSig] int GetCount(out uint n);
        [PreserveSig] int GetAt(uint i, out Key k);
        [PreserveSig] int GetValue(ref Key k, out Value v);
        [PreserveSig] int SetValue(ref Key k, ref Value v);
        [PreserveSig] int Commit();
    }
    [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr hWnd, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IPropertyStore store);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern int SetCurrentProcessExplicitAppUserModelID(string id);

    public static void SetProcess(string id) { SetCurrentProcessExplicitAppUserModelID(id); }
    static void Set(IPropertyStore s, uint id, string text) {
        Key k = new Key(id); Value v = new Value();
        if (text != null) { v.Type = 31; v.Text = Marshal.StringToCoTaskMemUni(text); }   // VT_LPWSTR
        try { s.SetValue(ref k, ref v); } finally { if (v.Text != IntPtr.Zero) Marshal.FreeCoTaskMem(v.Text); }
    }
    // What a pinned button starts, with which name and icon. Windows wants the properties removed before the window goes away.
    static void Apply(IntPtr hWnd, string id, string exe, string name) {
        Guid iid = typeof(IPropertyStore).GUID; IPropertyStore s;
        if (SHGetPropertyStoreForWindow(hWnd, ref iid, out s) != 0 || s == null) return;
        bool on = id != null;
        Set(s, 2, on ? "\"" + exe + "\"" : null); Set(s, 4, on ? name : null); Set(s, 3, on ? exe + ",0" : null); Set(s, 5, id);
        s.Commit(); Marshal.ReleaseComObject(s);
    }
    public static void SetWindow(Form f, string id, string exe, string name) {
        f.HandleCreated += delegate { Apply(f.Handle, id, exe, name); };
        f.HandleDestroyed += delegate { Apply(f.Handle, null, null, null); };
        if (f.IsHandleCreated) Apply(f.Handle, id, exe, name);
    }
}

public static class UiStyle {
    // Set from the theme (02-theme-and-startup.ps1)
    public static Color Focus = Color.Teal, On = Color.Teal, OnText = Color.White, Line = Color.Gray, Soft = Color.Gray, Field = Color.White, Dot = Color.Gold;

    static GraphicsPath Path(RectangleF r, float rad) {
        GraphicsPath p = new GraphicsPath();
        float d = Math.Min(rad * 2, Math.Min(r.Width, r.Height));
        if (d < 1) { p.AddRectangle(r); return p; }
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }
    public static void Round(Graphics g, Color c, RectangleF r, float rad) {
        SmoothingMode sm = g.SmoothingMode; PixelOffsetMode po = g.PixelOffsetMode;
        g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.Half;
        using (GraphicsPath p = Path(r, rad)) using (SolidBrush b = new SolidBrush(c)) g.FillPath(b, p);
        g.SmoothingMode = sm; g.PixelOffsetMode = po;
    }
    public static void RoundLine(Graphics g, Color c, Rectangle r, float rad, float w) {
        SmoothingMode sm = g.SmoothingMode; PixelOffsetMode po = g.PixelOffsetMode;
        g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.Half;
        RectangleF f = new RectangleF(r.X + w / 2, r.Y + w / 2, r.Width - w, r.Height - w);
        using (GraphicsPath p = Path(f, rad)) using (Pen n = new Pen(c, w)) g.DrawPath(n, p);
        g.SmoothingMode = sm; g.PixelOffsetMode = po;
    }
    public static Color Mix(Color a, Color b, double t) {
        return Color.FromArgb((int)(a.R + (b.R - a.R) * t), (int)(a.G + (b.G - a.G) * t), (int)(a.B + (b.B - a.B) * t));
    }
    public static Color Behind(Control c) { return c.Parent == null ? SystemColors.Control : c.Parent.BackColor; }
}

public class UiButton : Button {
    bool over, down;
    int radius = 8;
    public int Radius { get { return radius; } set { radius = value; Invalidate(); } }
    // Small mark after the text (a changed preset) and a glyph at the right end (a menu arrow)
    bool dot; string glyph = ""; Font glyphFont;
    public bool Dot { get { return dot; } set { dot = value; Invalidate(); } }
    public string Glyph { get { return glyph; } set { glyph = value; Invalidate(); } }
    public Font GlyphFont { get { return glyphFont; } set { glyphFont = value; } }

    public UiButton() {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        FlatStyle = FlatStyle.Flat; Cursor = Cursors.Hand;
    }
    protected override void OnMouseEnter(EventArgs e) { over = true; base.OnMouseEnter(e); Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { over = false; down = false; base.OnMouseLeave(e); Invalidate(); }
    protected override void OnMouseDown(MouseEventArgs e) { down = e.Button == MouseButtons.Left; base.OnMouseDown(e); Invalidate(); }
    protected override void OnMouseUp(MouseEventArgs e) { down = false; base.OnMouseUp(e); Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics; Rectangle r = ClientRectangle;
        g.Clear(UiStyle.Behind(this));
        Color c = BackColor;
        if (Enabled && (over || down)) {
            c = FlatAppearance.MouseOverBackColor.IsEmpty ? UiStyle.Mix(BackColor, Color.Black, 0.06) : FlatAppearance.MouseOverBackColor;
            if (down) c = UiStyle.Mix(c, Color.Black, 0.06);
        }
        if (c.A > 0) UiStyle.Round(g, c, r, radius);
        if (FlatAppearance.BorderSize > 0 && !FlatAppearance.BorderColor.IsEmpty) UiStyle.RoundLine(g, FlatAppearance.BorderColor, r, radius, 1);
        if (Focused && ShowFocusCues) UiStyle.RoundLine(g, UiStyle.Focus, r, radius, 2);

        int pad = TextAlign == ContentAlignment.MiddleCenter ? 4 : 6;
        Rectangle t = new Rectangle(r.X + pad, r.Y, r.Width - pad * 2, r.Height);
        Color fc = Enabled ? ForeColor : (BackColor.GetBrightness() < 0.4f ? UiStyle.Mix(ForeColor, BackColor, 0.45) : UiStyle.Soft);
        if (glyph.Length > 0 && glyphFont != null) {
            UiText.DrawText(g, glyph, glyphFont, new Rectangle(r.Right - 30, r.Y + 1, 20, r.Height), fc, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
            t.Width -= 20;
        }
        if (dot) t.Width -= 14;
        TextFormatFlags f = TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding;
        if (TextAlign == ContentAlignment.MiddleLeft) f |= TextFormatFlags.Left;
        else if (TextAlign == ContentAlignment.MiddleRight) f |= TextFormatFlags.Right;
        else f |= TextFormatFlags.HorizontalCenter;
        Size one = UiText.MeasureText(g, Text, Font, new Size(int.MaxValue, int.MaxValue), f);
        if (one.Width > t.Width && r.Height >= Font.Height * 2) {
            Size two = UiText.MeasureText(g, Text, Font, new Size(t.Width, int.MaxValue), f | TextFormatFlags.WordBreak);
            UiText.DrawText(g, Text, Font, new Rectangle(t.X, r.Y + Math.Max(0, (r.Height - two.Height) / 2), t.Width, r.Height), fc, f | TextFormatFlags.WordBreak | TextFormatFlags.EndEllipsis);
        } else UiText.DrawText(g, Text, Font, t, fc, f | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
        if (dot) {
            int w = Math.Min(one.Width, t.Width), x = TextAlign == ContentAlignment.MiddleCenter ? t.X + (t.Width + w) / 2 : t.X + w;
            UiStyle.Round(g, UiStyle.Dot, new RectangleF(x + 7, r.Height / 2f - 3.5f, 7, 7), 3.5f);
        }
    }
}

// One of the choices next to each other
public class UiSegment : RadioButton {
    public UiSegment() {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        Appearance = Appearance.Button; FlatStyle = FlatStyle.Flat; Cursor = Cursors.Hand;
    }
    protected override void OnCheckedChanged(EventArgs e) { base.OnCheckedChanged(e); Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.Clear(UiStyle.Behind(this));
        if (Checked) UiStyle.Round(e.Graphics, Enabled ? UiStyle.On : UiStyle.Line, ClientRectangle, 7);
        if (Focused && ShowFocusCues) UiStyle.RoundLine(e.Graphics, UiStyle.Focus, ClientRectangle, 7, 2);
        UiText.DrawText(e.Graphics, Text, Font, ClientRectangle, Checked ? UiStyle.OnText : (Enabled ? ForeColor : UiStyle.Soft),
            TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
    }
}

public class UiCheck : CheckBox {
    public UiCheck() {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        Cursor = Cursors.Hand;
    }
    protected override void OnCheckStateChanged(EventArgs e) { base.OnCheckStateChanged(e); Invalidate(); }
    public override Size GetPreferredSize(Size s) {
        Size t = UiText.MeasureText(Text, Font, new Size(int.MaxValue, int.MaxValue), TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding);
        return new Size(26 + t.Width, Math.Max(20, t.Height + 4));
    }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics; g.Clear(UiStyle.Behind(this));
        Rectangle b = new Rectangle(1, (Height - 16) / 2, 16, 16);
        if (CheckState == CheckState.Unchecked) {
            UiStyle.Round(g, UiStyle.Field, b, 4); UiStyle.RoundLine(g, UiStyle.Line, b, 4, 1.4f);
        } else {
            UiStyle.Round(g, Enabled ? UiStyle.On : UiStyle.Line, b, 4);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using (Pen p = new Pen(UiStyle.OnText, 2f)) {
                if (CheckState == CheckState.Checked) g.DrawLines(p, new PointF[] { new PointF(b.X + 3.6f, b.Y + 8f), new PointF(b.X + 6.8f, b.Y + 11.2f), new PointF(b.X + 12.2f, b.Y + 4.8f) });
                else g.DrawLine(p, b.X + 4, b.Y + 8, b.X + 12, b.Y + 8);
            }
        }
        if (Focused && ShowFocusCues) UiStyle.RoundLine(g, UiStyle.Focus, new Rectangle(b.X - 1, b.Y - 1, 18, 18), 5, 1.5f);
        UiText.DrawText(g, Text, Font, new Rectangle(24, 0, Width - 24, Height), Enabled ? ForeColor : UiStyle.Soft,
            TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPadding | TextFormatFlags.SingleLine);
    }
}

// Rounded background of an input or of a note
public class UiField : Panel {
    public int Radius = 8;
    public bool FocusLine = true;   // off for a group of choices: the filled one is mark enough
    public UiField() { SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true); }
    protected override void OnPaintBackground(PaintEventArgs e) {
        e.Graphics.Clear(UiStyle.Behind(this));
        UiStyle.Round(e.Graphics, BackColor, ClientRectangle, Radius);
        if (FocusLine && ContainsFocus) UiStyle.RoundLine(e.Graphics, UiStyle.Focus, ClientRectangle, Radius, 2);
    }
}

// Drop-down that does not flicker: Windows Forms repaints a flat one each time the mouse enters or leaves it,
// background first and text after it. Here the mouse changes nothing and every picture is prepared in memory.
public class UiCombo : ComboBox {
    [StructLayout(LayoutKind.Sequential)] struct PaintInfo { public IntPtr Hdc; public bool Erase; public int L, T, R, B; public bool Restore, Update; [MarshalAs(UnmanagedType.ByValArray, SizeConst = 32)] public byte[] Rest; }
    [StructLayout(LayoutKind.Sequential)] struct DrawInfo { public int Type, Id, Item, Action, State; public IntPtr Window, Hdc; public int L, T, R, B; public IntPtr Data; }
    [DllImport("user32.dll")] static extern IntPtr BeginPaint(IntPtr h, out PaintInfo p);
    [DllImport("user32.dll")] static extern bool EndPaint(IntPtr h, ref PaintInfo p);

    [DllImport("user32.dll")] static extern bool GetUpdateRect(IntPtr h, IntPtr r, bool erase);
    [DllImport("user32.dll")] static extern bool ValidateRect(IntPtr h, IntPtr r);

    bool Own { get { return DrawMode == DrawMode.OwnerDrawFixed && DropDownStyle == ComboBoxStyle.DropDownList; } }
    protected override void OnMouseEnter(EventArgs e) { }
    protected override void OnMouseLeave(EventArgs e) { }
    protected override void OnDrawItem(DrawItemEventArgs e) {
        if (e.Bounds.Width < 1 || e.Bounds.Height < 1) return;
        using (BufferedGraphics b = BufferedGraphicsManager.Current.Allocate(e.Graphics, e.Bounds)) {
            base.OnDrawItem(new DrawItemEventArgs(b.Graphics, e.Font, e.Bounds, e.Index, e.State, e.ForeColor, e.BackColor));
            b.Render(e.Graphics);
        }
    }
    void DrawClosed(Graphics target) {
        using (BufferedGraphics b = BufferedGraphicsManager.Current.Allocate(target, ClientRectangle)) {
            b.Graphics.Clear(BackColor);
            if (SelectedIndex >= 0) base.OnDrawItem(new DrawItemEventArgs(b.Graphics, Font, new Rectangle(3, 3, Width - 23, Height - 6), SelectedIndex, DrawItemState.ComboBoxEdit, ForeColor, BackColor));
            b.Render(target);
        }
    }
    protected override void WndProc(ref Message m) {
        if (m.Msg == 0x200 || m.Msg == 0x2A3) {   // WM_MOUSEMOVE, WM_MOUSELEAVE: Windows wants to redraw it as well
            bool waiting = GetUpdateRect(Handle, IntPtr.Zero, false);
            base.WndProc(ref m);
            if (!waiting && IsHandleCreated) ValidateRect(Handle, IntPtr.Zero);
            return;
        }
        if (Own && Width > 24 && Height > 6) {
            if (m.Msg == 0x14) { m.Result = (IntPtr)1; return; }   // WM_ERASEBKGND
            if (m.Msg == 0x0F && m.WParam == IntPtr.Zero) {        // WM_PAINT
                PaintInfo p; IntPtr dc = BeginPaint(Handle, out p);
                try { using (Graphics g = Graphics.FromHdc(dc)) DrawClosed(g); } finally { EndPaint(Handle, ref p); }
                m.Result = IntPtr.Zero; return;
            }
            if (m.Msg == 0x318 || (m.Msg == 0x0F && m.WParam != IntPtr.Zero)) { using (Graphics g = Graphics.FromHdc(m.WParam)) DrawClosed(g); return; }   // WM_PRINTCLIENT
            if (m.Msg == 0x202B && (((DrawInfo)Marshal.PtrToStructure(m.LParam, typeof(DrawInfo))).State & (int)DrawItemState.ComboBoxEdit) != 0) {   // WM_DRAWITEM of the closed box
                Invalidate(); m.Result = (IntPtr)1; return;
            }
        }
        base.WndProc(ref m);
    }
}

// Headlines (the bundled font) are drawn by GDI+: GDI smooths that font only sideways, which leaves steps on every curve.
// Everything else is Segoe UI, drawn by GDI like in the rest of Windows, which is sharper at small sizes.
public static class UiText {
    public static bool Bundled(Font f) { return f.Name.StartsWith("Bricolage"); }
    public static TextRenderingHint HintFor(Font f) { return Bundled(f) ? TextRenderingHint.AntiAliasGridFit : TextRenderingHint.ClearTypeGridFit; }
    static readonly Bitmap bmp = new Bitmap(1, 1);
    static Graphics screen;
    static StringFormat Format(TextFormatFlags f) {
        StringFormat s = new StringFormat(StringFormat.GenericTypographic);
        s.FormatFlags = StringFormatFlags.MeasureTrailingSpaces | StringFormatFlags.NoClip;
        if ((f & TextFormatFlags.WordBreak) == 0) s.FormatFlags |= StringFormatFlags.NoWrap;
        s.Alignment = (f & TextFormatFlags.Right) != 0 ? StringAlignment.Far : (f & TextFormatFlags.HorizontalCenter) != 0 ? StringAlignment.Center : StringAlignment.Near;
        s.LineAlignment = (f & TextFormatFlags.VerticalCenter) != 0 ? StringAlignment.Center : StringAlignment.Near;
        s.Trimming = (f & TextFormatFlags.EndEllipsis) != 0 ? StringTrimming.EllipsisCharacter : StringTrimming.None;
        return s;
    }
    public static void DrawText(Graphics g, string text, Font font, Rectangle r, Color c, TextFormatFlags f) {
        if (!Bundled(font)) {
            // Without the flag GDI ignores the origin of g: in a buffer for a single row the text would land outside of it
            TextRenderer.DrawText(g, text, font, r, c, f | TextFormatFlags.PreserveGraphicsTranslateTransform); return;
        }
        TextRenderingHint old = g.TextRenderingHint; g.TextRenderingHint = HintFor(font);
        using (StringFormat s = Format(f)) using (SolidBrush b = new SolidBrush(c)) g.DrawString(text, font, b, r, s);
        g.TextRenderingHint = old;
    }
    public static Size MeasureText(Graphics g, string text, Font font, Size max, TextFormatFlags f) {
        if (string.IsNullOrEmpty(text)) return new Size(0, font.Height);
        if (!Bundled(font)) return TextRenderer.MeasureText(g, text, font, max, f);
        TextRenderingHint old = g.TextRenderingHint; g.TextRenderingHint = HintFor(font);
        try {
            using (StringFormat s = Format(f)) {
                bool wrap = (f & TextFormatFlags.WordBreak) != 0;
                SizeF z = g.MeasureString(text, font, new SizeF(wrap ? max.Width : 100000f, 100000f), s);
                return new Size((int)Math.Ceiling(z.Width) + 1, (int)Math.Ceiling(z.Height));
            }
        } finally { g.TextRenderingHint = old; }
    }
    public static Size MeasureText(string text, Font font, Size max, TextFormatFlags f) {
        if (screen == null) screen = Graphics.FromImage(bmp);
        return MeasureText(screen, text, font, max, f);
    }
    public static Size MeasureText(string text, Font font) {
        if (!Bundled(font)) return TextRenderer.MeasureText(text, font);
        Size s = MeasureText(text, font, Size.Empty, TextFormatFlags.NoPrefix); return new Size(s.Width + font.Height / 2, s.Height);
    }
}

// Labels that are only paler while the app works (Windows draws disabled texts embossed, unreadable on dark)
public static class UiPale {
    public static void Draw(Label l, Graphics g) {
        TextFormatFlags f = TextFormatFlags.NoPrefix;
        string a = l.TextAlign.ToString();
        if (a.EndsWith("Right")) f |= TextFormatFlags.Right; else if (a.EndsWith("Center")) f |= TextFormatFlags.HorizontalCenter;
        if (a.StartsWith("Middle")) f |= TextFormatFlags.VerticalCenter;
        if (l.AutoEllipsis) f |= TextFormatFlags.EndEllipsis | TextFormatFlags.SingleLine; else f |= TextFormatFlags.WordBreak;
        Color back = l.BackColor.A == 0 ? UiStyle.Behind(l) : l.BackColor;
        g.Clear(back);   // a LinkLabel does not paint its background on its own
        int pad = 0;   // the same margin as a normal label: GDI adds its own
        if (l.UseCompatibleTextRendering) { pad = (int)Math.Round(l.Font.SizeInPoints / 72f * g.DpiX / 6); f |= TextFormatFlags.NoPadding; }
        UiText.DrawText(g, l.Text, l.Font, new Rectangle(pad, 0, l.Width - 2 * pad, l.Height), UiStyle.Mix(l.ForeColor, back, 0.4), f);
    }
}
public class UiLabel : Label {
    public UiLabel() { UseCompatibleTextRendering = false; }
    protected override void OnFontChanged(EventArgs e) { UseCompatibleTextRendering = UiText.Bundled(Font); base.OnFontChanged(e); }
    protected override void OnPaint(PaintEventArgs e) { e.Graphics.TextRenderingHint = UiText.HintFor(Font); if (Enabled) base.OnPaint(e); else UiPale.Draw(this, e.Graphics); } }
public class UiLink : LinkLabel {
    public UiLink() { UseCompatibleTextRendering = false; }
    protected override void OnFontChanged(EventArgs e) { UseCompatibleTextRendering = UiText.Bundled(Font); base.OnFontChanged(e); }
    protected override void OnPaint(PaintEventArgs e) { e.Graphics.TextRenderingHint = UiText.HintFor(Font); if (Enabled) base.OnPaint(e); else UiPale.Draw(this, e.Graphics); } }

// Thin progress line in the colors of the app
public class UiProgress : Control {
    int max = 100, val, pos; ProgressBarStyle style = ProgressBarStyle.Continuous; Timer timer = new Timer();
    public int Maximum { get { return max; } set { max = Math.Max(1, value); Invalidate(); } }
    public int Value { get { return val; } set { val = value; Invalidate(); } }
    public ProgressBarStyle Style { get { return style; } set { style = value; pos = 0; Run(); Invalidate(); } }
    public UiProgress() {
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true); TabStop = false;
        timer.Interval = 30; timer.Tick += delegate { pos = (pos + 2) % 130; Invalidate(); };
    }
    void Run() { timer.Enabled = Visible && style == ProgressBarStyle.Marquee; }
    protected override void OnVisibleChanged(EventArgs e) { base.OnVisibleChanged(e); Run(); }
    protected override void Dispose(bool disposing) { if (disposing) timer.Dispose(); base.Dispose(disposing); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.Clear(BackColor);
        float x = 0, w = (float)Width * Math.Min(val, max) / max;
        if (style == ProgressBarStyle.Marquee) { x = Width * (pos - 30) / 100f; w = Width * 0.3f; }
        using (SolidBrush b = new SolidBrush(ForeColor)) e.Graphics.FillRectangle(b, x, 0, w, Height);
    }
}

// Outline of a picture in the real aspect ratio (not filled: a filled one looks like a bar of a chart); paler when the rule is off
public class UiShape : Control {
    double ratio = 1; bool outline;
    public double Ratio { get { return ratio; } set { ratio = value; Invalidate(); } }
    public bool Outline { get { return outline; } set { outline = value; Invalidate(); } }
    public UiShape() { SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true); TabStop = false; }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.Clear(UiStyle.Behind(this));
        int w = Math.Min(Width, (int)Math.Round(Height * ratio)), h = Math.Min(Height, (int)Math.Round(w / ratio));
        Rectangle r = new Rectangle(0, (Height - h) / 2, w, h);
        UiStyle.RoundLine(e.Graphics, outline ? UiStyle.Mix(UiStyle.Line, UiStyle.Behind(this), 0.45) : ForeColor, r, 2, outline ? 1.2f : 1.8f);
    }
}

// Order and grouping of the folders in the preview
public static class UiFolders {
    static bool IsYear(string s) {
        if (s.Length < 4 || (s.Length > 4 && s[4] != '-')) return false;
        for (int i = 0; i < 4; i++) if (s[i] < '0' || s[i] > '9') return false;
        return true;
    }
    static bool IsDay(string s) { return s.Length == 10 && IsYear(s) && s[7] == '-'; }

    // Without a date first (easily overlooked at the end of a long list), then the newest dates, other names from A to Z
    public static string[] Sort(string[] paths, string noDate) {
        string[] keys = new string[paths.Length];
        for (int i = 0; i < paths.Length; i++) {
            string[] c = paths[i].Split('\\');
            bool nd = false;
            for (int k = 0; k < c.Length; k++) {
                if (c[k] == noDate) { nd = true; continue; }
                if (!IsYear(c[k])) continue;
                char[] x = c[k].ToCharArray();
                for (int j = 0; j < x.Length; j++) if (x[j] >= '0' && x[j] <= '9') x[j] = (char)('0' + '9' - x[j]);
                c[k] = new string(x);
            }
            keys[i] = (nd ? "0" : "1") + string.Join("\u0001", c);
        }
        string[] res = (string[])paths.Clone();
        Array.Sort(keys, res, StringComparer.OrdinalIgnoreCase);
        return res;
    }
    static string Key(string[] c, int level) {
        if (level == 0) return IsYear(c[0]) ? c[0].Substring(0, 4) : c[0];
        if (level == 1) return IsDay(c[0]) ? c[0].Substring(0, 7) : c[0];
        if (level == 2 && c.Length > 1 && IsDay(c[1])) return c[1].Substring(0, 7);
        return string.Join("\\", c, 0, Math.Min(c.Length, level));
    }
    // Group of every folder, or null when a plain list is easier to read
    public static string[] Groups(string[] paths, string noDate, int plainMax) {
        if (paths.Length <= plainMax) return null;
        for (int level = 0; level < 4; level++) {
            string[] g = new string[paths.Length]; HashSet<string> set = new HashSet<string>(StringComparer.OrdinalIgnoreCase); int n = 0;
            for (int i = 0; i < paths.Length; i++) {
                string[] c = paths[i].Split('\\');
                if (c[0] == noDate) { g[i] = noDate; continue; }
                g[i] = Key(c, level); set.Add(g[i]); n++;
            }
            if (set.Count >= 2 && set.Count < n) return g;
        }
        return null;
    }
    // How many folders would be left with months (or years) instead of days (or months)
    public static int CountCoarser(string[] paths, bool years) {
        HashSet<string> set = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (string p in paths) {
            string[] c = p.Split('\\');
            for (int k = 0; k < c.Length; k++) if (IsYear(c[k])) c[k] = years ? c[k].Substring(0, 4) : (c[k].Length > 7 ? c[k].Substring(0, 7) : c[k]);
            set.Add(string.Join("\\", c));
        }
        return set.Count;
    }
}
