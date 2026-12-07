; Virtuoso under xvfb-run: pictures of the block's transistor-level layout
; -> build/img/oa_layout.png (whole block) and oa_layout_zoom.png (a corner,
; where the devices show).   env: C2V_OALIB DESIGN_TOP C2V_BUILD
procedure( c2vSnap(win file)
    hiRedraw(win)
    if( errset(hiExportImage(?fileName file ?window win ?width 1600 ?height 1600) t)
        printf("[INFO]: wrote %s\n" file)
        printf("[ERROR]: hiExportImage failed for %s\n" file)))

let( (win img box x0 y0)
    img = strcat(getShellEnvVar("C2V_BUILD") "/img/")
    win = geOpen(?lib getShellEnvVar("C2V_OALIB") ?cell getShellEnvVar("DESIGN_TOP")
                 ?view "layout" ?mode "r")
    when( win
        hiResizeWindow(win list(0:0 1600:1600))
        win->stopLevel = 32
        hiZoomAbsoluteScale(win 0.9)
        c2vSnap(win strcat(img "oa_layout.png"))
        box = geGetEditCellView(win)~>bBox
        x0 = caar(box)  y0 = cadar(box)
        hiZoomIn(win list(x0:y0 (x0 + 50.0):(y0 + 50.0)))
        c2vSnap(win strcat(img "oa_layout_zoom.png")))
)
exit()
