#!/usr/bin/env python3
"""Assemble Tehran Bimarz teaser (16:9) and vertical cut (9:16) from rendered frame sequences."""
import os, subprocess, sys, glob
from PIL import Image, ImageDraw, ImageFont

FR = "/workspace/work/teaser_frames/"
WK = "/workspace/work/teaser_build/"
OUT = "/workspace/output/"
MUSIC = "/workspace/work/music/theme_master.wav"
BAR = 4 * 60 / 92.0
DROP_T = 8 * BAR
OUTRO_T = 28 * BAR
XF = 0.5
FPS = 30
os.makedirs(WK, exist_ok=True)

def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(" ".join(cmd)); print(r.stderr[-3000:]); sys.exit(1)
    return r

# (shot dir, transition-into-this-shot) ; "cut" = hard cut, else crossfade
MAIN = [("s1_loader", None), ("s1b_reveal", "cut"), ("s2b_aerial", "fade"), ("s2_creator", "fade"),
        ("s3_bus", "fade"), ("s3b_street", "fade"), ("s4_traffic", "fade"), ("s4b_door", "fade"),
        ("s4c_drive", "fade"), ("s7c_mosque", "fade"), ("s7d_park", "fade"), ("s5_super", "fade"),
        ("s5b_clothes", "fade", 0.5, 2.0), ("s5e_wardrobe", "fade"), ("s5c_fridge", "fade"), ("s5d_toaster", "fade"),
        ("s5f_sofa", "fade"), ("s6_phone", "fade", 0.3, 3.7), ("s6b_chat", "fade"), ("s7a_gunshop", "fade"),
        ("s7_guns", "fade"), ("s7b_wanted", "fade"), ("s8_title", "fade")]
# vertical: (shot, crop x of a 608-wide window, trim start s, trim dur s)
VERT = [("s2b_aerial", 656, 0.5, 3.0), ("s2_creator", 1200, 0.0, 4.2), ("s3b_street", 656, 0.5, 4.0),
        ("s4_traffic", 656, 0.5, 3.2), ("s4b_door", 640, 0.0, 3.2), ("s4c_drive", 656, 0.5, 3.8),
        ("s5e_wardrobe", 1200, 0.0, 3.4), ("s5c_fridge", 700, 0.0, 2.6), ("s6_phone", 1255, 0.4, 3.8),
        ("s7_guns", 656, 0.0, 3.0), ("s7b_wanted", 656, 0.0, 3.4), ("s8_title", 656, 0.0, 6.0)]

def frdir(shot):
    for base in ("/tmp/teaser_frames/", FR):
        if glob.glob(base + shot + "/*.jpg"):
            return base
    return FR

def nframes(shot):
    return len(glob.glob(frdir(shot) + shot + "/*.jpg"))

def title_overlays():
    fb = "/workspace/work/teaser_proj/assets/fonts/Vazirmatn-Bold.ttf"
    fr = "/workspace/work/teaser_proj/assets/fonts/Vazirmatn-Regular.ttf"
    for name, W, H, s1, s2 in [("title_h", 1920, 1080, 168, 88), ("title_v", 608, 1080, 104, 62)]:
        for part, txt, size, col, y, f in [("a", "تهران بی‌مرز", s1, (253, 233, 181, 255), 0.45, fb),
                                           ("b", "به‌زودی", s2, (242, 88, 74, 255), 0.62, fr)]:
            im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            d = ImageDraw.Draw(im)
            ft = ImageFont.truetype(f, size, layout_engine=ImageFont.Layout.RAQM)
            d.text((W // 2 + 4, int(H * y) + 6), txt, font=ft, fill=(0, 0, 0, 150), anchor="mm", direction="rtl")
            d.text((W // 2, int(H * y)), txt, font=ft, fill=col, anchor="mm", direction="rtl")
            im.save(WK + f"{name}_{part}.png")

def clip(shot, out, vf="", title=None, start=None, dur=None):
    if os.path.exists(out) and os.environ.get("REUSE") == "1":
        return
    src = frdir(shot) + shot + "/%04d.jpg"
    cmd = ["ffmpeg", "-v", "error", "-y", "-framerate", str(FPS), "-i", src]
    fc = "[0:v]" + (vf + "," if vf else "") + "format=yuv420p,setsar=1[v0]"
    last = "v0"
    if start is not None:
        fc = fc.replace("[0:v]", f"[0:v]trim=start={start}:duration={dur},setpts=PTS-STARTPTS,")
    if title:
        cmd += ["-loop", "1", "-t", "8", "-framerate", str(FPS), "-i", WK + title + "_a.png",
                "-loop", "1", "-t", "8", "-framerate", str(FPS), "-i", WK + title + "_b.png"]
        fc += (";[1:v]format=rgba,fade=t=in:st=0.9:d=0.9:alpha=1[ta];[2:v]format=rgba,fade=t=in:st=2.1:d=0.7:alpha=1[tb]"
               f";[{last}][ta]overlay=0:0:shortest=1[v1];[v1][tb]overlay=0:0:shortest=1,format=yuv420p[v2]")
        last = "v2"
    cmd += ["-filter_complex", fc, "-map", f"[{last}]", "-r", str(FPS), "-c:v", "libx264", "-preset", "veryfast",
            "-crf", "14", "-pix_fmt", "yuv420p", out + ".tmp.mp4"]
    run(cmd)
    os.replace(out + ".tmp.mp4", out)

def dur_of(f):
    r = run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", f])
    return float(r.stdout.strip())

def chain(clips, trans, out_v):
    """xfade chain; returns start time of each clip in the output."""
    durs = [dur_of(c) for c in clips]
    cmd = ["ffmpeg", "-v", "error", "-y"]
    for c in clips:
        cmd += ["-i", c]
    fc, prev, t, starts = [], "n0", durs[0], [0.0]
    for i in range(len(clips)):
        fc.append(f"[{i}:v]settb=AVTB,setpts=PTS-STARTPTS,fps={FPS},format=yuv420p[n{i}]")
    for i in range(1, len(clips)):
        lab = f"x{i}"
        if trans[i] == "cut":
            fc.append(f"[{prev}][n{i}]concat=n=2:v=1:a=0,settb=AVTB,fps={FPS}[{lab}]")
            starts.append(t); t += durs[i]
        else:
            off = t - XF
            fc.append(f"[{prev}][n{i}]xfade=transition=fade:duration={XF}:offset={off:.4f}[{lab}]")
            starts.append(off); t = off + durs[i]
        prev = lab
    cmd += ["-filter_complex", ";".join(fc), "-map", f"[{prev}]", "-c:v", "libx264", "-preset", "veryfast",
            "-crf", "16", "-pix_fmt", "yuv420p", "-r", str(FPS), out_v]
    run(cmd)
    return starts, t

def mux(video, audio_filter, out):
    d = dur_of(video)
    af = audio_filter + f",afade=t=out:st={d - 1.8:.3f}:d=1.8,atrim=0:{d:.3f}"
    run(["ffmpeg", "-v", "error", "-y", "-i", video, "-i", MUSIC, "-filter_complex", f"[1:a]{af}[a]",
         "-map", "0:v", "-map", "[a]", "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-pix_fmt", "yuv420p",
         "-r", str(FPS), "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", "-shortest", "/tmp/_mux.mp4"])
    import shutil
    shutil.copyfile("/tmp/_mux.mp4", out)

def main_teaser():
    clips, trans = [], []
    for ent in MAIN:
        shot, tr = ent[0], ent[1]
        if nframes(shot) == 0:
            print("SKIP missing", shot); continue
        if len(ent) > 2:
            c = WK + shot + "_trim.mp4"
            clip(shot, c, start=ent[2], dur=ent[3])
        else:
            c = WK + shot + ".mp4"
            clip(shot, c, title="title_h" if shot == "s8_title" else None)
        clips.append(c); trans.append(tr)
    starts, total = chain(clips, trans, WK + "main_video.mp4")
    names = [os.path.basename(c)[:-4].replace("_trim", "") for c in clips]
    t_street = starts[names.index("s3b_street")] if "s3b_street" in names else 20.0
    t_title = starts[names.index("s8_title")] if "s8_title" in names else total - 6
    # music: drop on the street fly-through; then jump into the outro for the title card
    off = DROP_T - t_street
    if off >= 0:
        a1 = f"atrim=start={off:.4f},asetpts=PTS-STARTPTS"
    else:
        a1 = f"adelay={-off * 1000:.0f}|{-off * 1000:.0f}"
    # main teaser timing already lands the outro near the title (checked below)
    print("street at %.2f title at %.2f music offset %.2f -> outro at video %.2f" % (t_street, t_title, off, OUTRO_T - off))
    mux(WK + "main_video.mp4", a1, OUT + "tehran-bimarz-teaser.mp4")
    for n, s in zip(names, starts):
        print("  %-14s %6.2f" % (n, s))
    print("total", total)

def vertical():
    clips = []
    for shot, x, st, du in VERT:
        if nframes(shot) == 0:
            print("SKIP missing", shot); continue
        c = WK + "v_" + shot + ".mp4"
        clip(shot, c, vf=f"crop=608:1080:{x}:0", title="title_v" if shot == "s8_title" else None,
             start=None if shot == "s8_title" else st, dur=du)
        clips.append(c)
    starts, total = chain(clips, [None] + ["fade"] * (len(clips) - 1), WK + "vert_video.mp4")
    t_street = starts[2]
    t_title = starts[-1]
    off = DROP_T - t_street
    # body: music from off; at the title, crossfade into the outro so its boom lands on the title
    body_len = t_title + 0.5
    a = (f"asplit=2[m1][m2];[m1]atrim=start={off:.4f}:duration={body_len + 1.0:.4f},asetpts=PTS-STARTPTS[b];"
         f"[m2]atrim=start={OUTRO_T - 0.5:.4f},asetpts=PTS-STARTPTS[o];[b][o]acrossfade=d=1.0:c1=tri:c2=tri")
    print("vertical: street at %.2f title at %.2f total %.2f" % (t_street, t_title, total))
    mux(WK + "vert_video.mp4", a, OUT + "tehran-bimarz-teaser-vertical.mp4")

if __name__ == "__main__":
    title_overlays()
    what = sys.argv[1:] or ["main", "vert"]
    if "main" in what: main_teaser()
    if "vert" in what: vertical()
