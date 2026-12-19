import lldb
def log(m):
    open('/tmp/tout32/cb.txt','a').write(m+'\n')
def on_cpe(frame, bp_loc, d):
    t = frame.GetThread(); p = t.GetProcess()
    ev = frame.FindRegister("rdi").GetValueAsUnsigned()
    def call(expr):
        r = frame.EvaluateExpression(expr); return r.GetValueAsSigned() if r.IsValid() else None
    ty = call("(long)CGEventGetType((void*)%d)" % ev)
    if ty in (13, 21):
        out = [call("(long)CGEventGetIntegerValueField((void*)%d, %d)" % (ev, f)) for f in range(64, 72)]
        flags = call("(long)CGEventGetFlags((void*)%d)" % ev)
        try:
            data = call("(long)CGEventCreateData((void*)0, (void*)%d)" % ev)
            ln = call("(long)CFDataGetLength((void*)%d)" % data); ptr = call("(long)CFDataGetBytePtr((void*)%d)" % data)
            err = lldb.SBError(); raw = frame.GetThread().GetProcess().ReadMemory(ptr, ln, err)
            log("   data %d bytes: %s" % (ln, raw.hex()))
        except Exception as e:
            log("   data error %s" % e)
        log("CPE type %s fields64..71 %s flags %s" % (ty, [hex(x) if x is not None else None for x in out], hex(flags) if flags is not None else None))
    return False
def on_act(frame, bp_loc, d):
    log("TSMHandleAppActivatedEvent called")
    for i, fr in enumerate(frame.GetThread()):
        if i > 40: break
        log("   %s %s" % (fr.GetFunctionName(), hex(fr.GetPC())))
    return False
def run():
    dbg = lldb.debugger; dbg.SetAsync(False)
    target = dbg.CreateTarget("/tmp/tout31/app")
    bp = target.BreakpointCreateByName("main"); bp.SetOneShot(True)
    err = lldb.SBError()
    proc = target.LaunchSimple(None, None, ".")
    base = None
    for m in target.module_iter():
        if "HIToolbox" in m.file.basename: pass
    syms = target.FindSymbols("TSMProcessRawKeyEvent")
    base = syms.GetContextAtIndex(0).symbol.GetStartAddress().GetLoadAddress(target)
    log("TSMProcessRawKeyEvent at %s" % hex(base))
    b1 = target.BreakpointCreateByAddress(base - 0x6c3fe); b1.SetScriptCallbackFunction("lldb2.on_cpe")
    b2 = target.BreakpointCreateByAddress(base + 0xb744); b2.SetScriptCallbackFunction("lldb2.on_act")
    proc.Continue()
    log("exited %s" % proc.GetState())
