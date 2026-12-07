; Virtuoso (batch): bind every standard-cell instance of the block's layout to
; the cell's transistor-level `layout` view.
;
; The oa stage runs def2oa with -refViews abstract, because placing flipped
; cells by their real layouts (which often reach past the row) shifts them a
; row. Abstract and layout share their origin, so switching the binding
; afterwards keeps every cell exactly where Innovus put it.
;   env: C2V_OALIB, DESIGN_TOP, PDK_CELL_LIB
;   run: virtuoso -nograph -replay swap_layout.il
let( (lib top cellLib cv n)
    lib = getShellEnvVar("C2V_OALIB")
    top = getShellEnvVar("DESIGN_TOP")
    cellLib = getShellEnvVar("PDK_CELL_LIB")
    cv = dbOpenCellViewByType(lib top "layout" "maskLayout" "a")
    unless( cv
        printf("[ERROR]: cannot open %s/%s/layout\n" lib top)
        exit())
    n = 0
    foreach( ih cv~>instHeaders
        when( ih~>libName == cellLib && ih~>viewName != "layout"
            dbSetInstHeaderMasterName(ih cellLib ih~>cellName "layout")
            n = n + length(ih~>instances)))
    dbSave(cv)
    dbClose(cv)
    printf("[INFO]: rebound %d %s instances to their layout view\n" n cellLib)
)
exit()
