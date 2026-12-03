using System;
using System.Drawing;
using System.Windows.Forms;
public class ThemedMenuRenderer : ToolStripProfessionalRenderer {
    public Color Back = Color.FromArgb(32, 32, 32);
    public Color Text = Color.FromArgb(240, 240, 240);
    public Color Dim = Color.FromArgb(150, 150, 150);
    public Color Hover = Color.FromArgb(62, 62, 62);
    public Color Line = Color.FromArgb(70, 70, 70);
    public ThemedMenuRenderer() : base() { RoundedEdges = false; }
    protected override void OnRenderToolStripBackground(ToolStripRenderEventArgs e) {
        using (var b = new SolidBrush(Back)) e.Graphics.FillRectangle(b, e.AffectedBounds);
    }
    protected override void OnRenderToolStripBorder(ToolStripRenderEventArgs e) {
        using (var p = new Pen(Line)) e.Graphics.DrawRectangle(p, 0, 0, e.AffectedBounds.Width - 1, e.AffectedBounds.Height - 1);
    }
    protected override void OnRenderMenuItemBackground(ToolStripItemRenderEventArgs e) {
        var r = new Rectangle(Point.Empty, e.Item.Size);
        Color c = (e.Item.Selected && e.Item.Enabled) ? Hover : Back;
        using (var b = new SolidBrush(c)) e.Graphics.FillRectangle(b, r);
    }
    protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) {
        e.TextColor = e.Item.Enabled ? Text : Dim;
        base.OnRenderItemText(e);
    }
    protected override void OnRenderItemCheck(ToolStripItemImageRenderEventArgs e) {
        using (var p = new Pen(Text, 2f)) {
            var r = e.ImageRectangle;
            e.Graphics.DrawLines(p, new Point[] { new Point(r.X + 3, r.Y + r.Height / 2), new Point(r.X + r.Width / 2 - 1, r.Bottom - 4), new Point(r.Right - 3, r.Y + 4) });
        }
    }
    protected override void OnRenderSeparator(ToolStripSeparatorRenderEventArgs e) {
        int y = e.Item.Height / 2;
        using (var p = new Pen(Line)) e.Graphics.DrawLine(p, 6, y, e.Item.Width - 6, y);
    }
    protected override void OnRenderArrow(ToolStripArrowRenderEventArgs e) {
        e.ArrowColor = e.Item.Enabled ? Text : Dim;
        base.OnRenderArrow(e);
    }
}
