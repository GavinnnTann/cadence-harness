; Virtuoso (batch): make the block's layout LVS-ready and reusable as a cell.
;
; def2oa brings pins across as shapes without text, and the supply ring as
; plain routing. PVS (and most decks) read port names from text on a pin
; layer, so:
;   * every signal pin gets a label with its name, on the label layer that
;     PDK_PIN_LABELS maps its metal to;
;   * each supply net (PDK_POWER_NET, PDK_GROUND_NET) gets a terminal and a
;     pin on its widest shape on PDK_SUPPLY_PIN_LAYER (a side of the ring).
;   env: C2V_OALIB DESIGN_TOP PDK_PIN_LABELS ("MET1:PIN:metal1 MET2:PIN:metal2 ...")
;        PDK_SUPPLY_PIN_LAYER PDK_POWER_NET PDK_GROUND_NET PDK_PIN_LABEL_HEIGHT
;   run: virtuoso -nograph -replay label_pins.il
procedure( c2vEnv(name default)
    let( (v) v = getShellEnvVar(name)
        if( v && v != "" then v else default)))

let( (lib top cv map height supplyLayer nLabels nSupply)
    lib = c2vEnv("C2V_OALIB" nil)
    top = c2vEnv("DESIGN_TOP" nil)
    height = evalstring(c2vEnv("PDK_PIN_LABEL_HEIGHT" "0.6"))
    supplyLayer = c2vEnv("PDK_SUPPLY_PIN_LAYER" nil)
    ; "MET1:PIN:metal1" -> ("MET1" ("PIN" "metal1"))
    map = nil
    foreach( e parseString(c2vEnv("PDK_PIN_LABELS" "") " ")
        let( (p) p = parseString(e ":")
            when( length(p) == 3
                map = cons(list(car(p) list(cadr(p) caddr(p))) map))))
    unless( map printf("[ERROR]: PDK_PIN_LABELS is empty\n") exit())
    cv = dbOpenCellViewByType(lib top "layout" "maskLayout" "a")
    unless( cv printf("[ERROR]: cannot open %s/%s/layout\n" lib top) exit())

    nLabels = 0
    foreach( term cv~>terminals
        foreach( pin term~>pins
            let( (fig lpp)
                fig = pin~>fig
                lpp = cadr(assoc(fig~>layerName map))
                when( lpp
                    dbCreateLabel(cv lpp centerBox(fig~>bBox) term~>name
                                  "centerCenter" "R0" "stick" height)
                    nLabels = nLabels + 1))))

    nSupply = 0
    foreach( name list(c2vEnv("PDK_POWER_NET" "VDD") c2vEnv("PDK_GROUND_NET" "VSS"))
        let( (net best area)
            net = dbFindNetByName(cv name)
            best = nil  area = 0
            when( net
                foreach( fig net~>figs
                    when( !supplyLayer || fig~>layerName == supplyLayer
                        let( (b a) b = fig~>bBox
                            a = (caadr(b) - caar(b)) * (cadadr(b) - cadar(b))
                            when( a > area best = fig area = a)))))
            when( best
                unless( net~>term dbCreateTerm(net name "inputOutput"))
                dbCreatePin(net best)
                let( (lpp) lpp = cadr(assoc(best~>layerName map))
                    when( lpp
                        dbCreateLabel(cv lpp centerBox(best~>bBox) name
                                      "centerCenter" "R90" "stick" height * 3)))
                nSupply = nSupply + 1)))
    dbSave(cv)
    dbClose(cv)
    printf("[INFO]: labelled %d signal pins, made %d supply pins\n" nLabels nSupply)
)
exit()
