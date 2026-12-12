"""Run the actual QML JavaScript functions without starting the desktop."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]
NODE = shutil.which("node")


def functions(path, receiver, names):
    source = (ROOT / path).read_text()
    found = {m[1]: m[2] for m in re.finditer(r"^    function (\w+)(\([^\n]*\) \{.*?^    \})", source, re.M | re.S)}
    return "\n".join(receiver + "." + name + " = function" + found[name] + ";" for name in names)


@unittest.skipUnless(NODE, "Node is needed to test extracted QML functions")
class RuntimeLogic(unittest.TestCase):
    def test_desktop_requests_queue_while_process_start_is_pending(self):
        code = '''const root={queue:[],working:false};const worker={running:false,command:[]};
const Qt={resolvedUrl:()=>({toString:()=>'/helper.py'})};\n'''
        code += functions("DesktopSettings.qml", "root", ("request", "next"))
        code += '''root.request(['plugins','list']);worker.running=false;
root.request(['wallpaper','list']);root.request(['applications','list']);
const first=worker.command.slice();const queued=root.queue.slice();
root.working=false;root.next();console.log(JSON.stringify({first,queued,second:worker.command}));'''
        result = self.run_js(code)
        self.assertEqual(result["first"][-2:], ["plugins", "list"])
        self.assertEqual(result["queued"], [["wallpaper", "list"], ["applications", "list"]])
        self.assertEqual(result["second"][-2:], ["wallpaper", "list"])

    def test_idle_times_follow_power_source_without_replacing_battery_preferences(self):
        code = '''const Prefs={idleAcDimAfter:300,idleAcLockAfter:1800,idleAcScreenOffAfter:3600,idleAcSuspendAfter:7200,
idleDimAfter:60,idleLockAfter:120,idleScreenOffAfter:300,idleSuspendAfter:600};const root={mainsProfile:false};\n'''
        code += functions("Idle.qml", "root", ("delay",))
        code += '''const battery=['dim','lock','screen','suspend'].map(k=>root.delay(k));root.mainsProfile=true;
const mains=['dim','lock','screen','suspend'].map(k=>root.delay(k));root.mainsProfile=false;
console.log(JSON.stringify({battery,mains,restored:root.delay('lock')}));'''
        self.assertEqual(self.run_js(code), {"battery": [60,120,300,600], "mains": [300,1800,3600,7200], "restored": 120})

    def run_js(self, code):
        result = subprocess.run([NODE, "-e", code], text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def test_system_cpu_guest_time_and_swapoff(self):
        code = "const root = {_prevTotal:-1,_prevIdle:-1,_prevRx:-1,_prevTx:-1,_prevAt:0,historyLength:60,cpuHistory:[],ramHistory:[],downHistory:[],upHistory:[]};\n"
        code += functions("Sys.qml", "root", ("push", "parse"))
        code += """
root.parse('@cpu\\ncpu 100 0 20 100 0 0 0 0 50 0\\n@mem\\nMemTotal: 1024000 kB\\nMemAvailable: 512000 kB\\nSwapTotal: 1024 kB\\nSwapFree: 512 kB');
const initialSwap = root.swap;
root.parse('@cpu\\ncpu 200 0 20 200 0 0 0 0 100 0\\n@mem\\nSwapTotal: 0 kB\\nSwapFree: 0 kB');
console.log(JSON.stringify({cpu:root.cpu, initialSwap, swap:root.swap, total:root.swapTotalGb, used:root.swapUsedGb}));
"""
        result = self.run_js(code)
        self.assertAlmostEqual(result["cpu"], 0.5)
        self.assertAlmostEqual(result["initialSwap"], 0.5)
        self.assertEqual([result[key] for key in ("swap", "total", "used")], [0, 0, 0])

    def test_timer_names_remain_neutral_and_custom_names_keep_their_marker(self):
        code = "const root={timers:[],uid:()=>String(root.timers.length)};\n"
        code += functions("Chrono.qml", "root", ("label", "update", "addTimer", "rename"))
        code += """
root.addTimer(15,'');root.addTimer(300,'5 min timer');
const initial=root.timers.map(t=>({label:t.label,autoLabel:t.autoLabel}));
root.rename('0','Tea');root.rename('1','');
console.log(JSON.stringify({initial,renamed:root.timers.map(t=>({label:t.label,autoLabel:t.autoLabel}))}));
"""
        self.assertEqual(self.run_js(code), {
            "initial": [{"label": "15 s timer", "autoLabel": True}, {"label": "5 min timer", "autoLabel": False}],
            "renamed": [{"label": "Tea", "autoLabel": False}, {"label": "5 min timer", "autoLabel": True}]})

    def test_settings_find_turkish_accents_and_english(self):
        core = (ROOT / "I18nCore.js").read_text().replace(".pragma library", "")
        code = "const Core = (() => {" + core + ";return {searchKey,lower,upper};})();\n"
        code += "const index={pages:[{key:'general',title:'Genel',label:'Genel',blurb:''}],keywords:{},rows:[{key:'general',card:'APPEARANCE',title:'Night light',description:'Screen colours'}]};\n"
        code += "const words={'Night light':'Gece ışığı','APPEARANCE':'GÖRÜNÜM','Screen colours':'Ekran renkleri'}; const I18n={language:'tr',tr:key=>words[key]||key};\n"
        code += functions("lucidprefs/SettingsIndex.qml", "index", ("norm", "hit", "score", "find", "both", "pretty"))
        code += "console.log(JSON.stringify(['ışık','ISIK','ışığı','ISIGI','night light','renkleri'].map(q=>index.find(q).filter(x=>x.kind==='row').length)));"
        self.assertEqual(self.run_js(code), [1, 1, 1, 1, 1, 1])

    def test_switcher_release_mode_uses_configured_shortcut(self):
        code = "const sw={}; let bind; const Keybinds={find:()=>bind}; const root=Keybinds;\n"
        code += functions("Keybinds.qml", "Keybinds", ("normCombo",))
        code += functions("lucidswitch/Switcher.qml", "sw", ("usesAltRelease",))
        code += """
const answers = ['ALT + Tab', 'ALT + SHIFT + Tab', 'CTRL + ALT + Tab', 'CONTROL + ALT + SHIFT + Tab', 'SUPER + ALT + Tab'].map(keys => { bind={keys}; return sw.usesAltRelease('switcher'); });
bind={keys:'ALT + Tab',enabled:false}; answers.push(sw.usesAltRelease('switcher'));
bind=null; answers.push(sw.usesAltRelease('switcher'));
console.log(JSON.stringify(answers));
"""
        self.assertEqual(self.run_js(code), [True, True, False, False, False, False, False])

    def test_switcher_captures_only_visible_tiles_and_streams_only_the_selection(self):
        code = "const view={contentY:200,height:400};const sw={open:true,visible:true};\n"
        code += functions("lucidswitch/Switcher.qml", "sw", ("previewMode",))
        code += """
const open=[sw.previewMode(0,200,true),sw.previewMode(200,150,false),sw.previewMode(350,150,true),sw.previewMode(600,150,true)];
sw.open=false;const fading=sw.previewMode(350,150,true);
sw.visible=false;const hidden=sw.previewMode(350,150,true);
console.log(JSON.stringify({open,fading,hidden}));
"""
        self.assertEqual(self.run_js(code), {"open": [0, 1, 2, 0], "fading": 1, "hidden": 0})

    def test_workspace_previews_stop_hidden_and_stream_only_hovered_windows(self):
        code = "const root={expanded:true};const expandedFace={visible:true};\n"
        code += functions("lucidbar/Workspaces.qml", "root", ("previewMode",))
        code += """
const open=[root.previewMode(false),root.previewMode(true)];
root.expanded=false;const fading=root.previewMode(true);
expandedFace.visible=false;const hidden=root.previewMode(true);
console.log(JSON.stringify({open,fading,hidden}));
"""
        self.assertEqual(self.run_js(code), {"open": [1, 2], "fading": 1, "hidden": 0})

    def test_filemanager_reveal_waits_for_listing_and_selects_multiple_items(self):
        code = """
const selected=[];const shown=[];
const tab={loading:false,index:{},selectOnly:i=>selected.push(['only',i]),toggle:i=>selected.push(['toggle',i])};
const win={tab,pendingReveal:['file:///a','file:///b']};const folderPane={show:i=>shown.push(i)};
"""
        code += functions("lucidlumen/LumenWindow.qml", "win", ("applyReveal",))
        code += "win.applyReveal();const waiting=win.pendingReveal.slice();tab.loading=true;win.applyReveal();tab.loading=false;tab.index={'file:///a':1,'file:///b':3};win.applyReveal();console.log(JSON.stringify({waiting,selected,shown,pending:win.pendingReveal}));"
        self.assertEqual(self.run_js(code), {"waiting": ["file:///a", "file:///b"], "selected": [["only", 1], ["toggle", 3]], "shown": [1], "pending": []})

    def test_filemanager_show_items_opens_parent_and_sets_reveal_after_window_creation(self):
        code = """
const later=[],opened=[],windows={};
const Qt={callLater:fn=>later.push(fn)};
const app={stateReady:true,openPaths:path=>{const id=String(opened.length);opened.push(path);windows[id]={applyReveal(){this.applied=this.pendingReveal;}};return id;},windowById:id=>windows[id]};
"""
        code += functions("lucidlumen/Lumen.qml", "app", ("fileManagerRequest",))
        code += """
app.fileManagerRequest({method:'ShowItems',uris:['file:///Downloads/a'],groups:[{parent:'file:///Downloads',uris:['file:///Downloads/a']}]});
const before=windows['0'].pendingReveal===undefined;later.forEach(fn=>fn());
console.log(JSON.stringify({opened,before,selected:windows['0'].applied}));
"""
        self.assertEqual(self.run_js(code), {"opened": ["file:///Downloads"], "before": True, "selected": ["file:///Downloads/a"]})

    def test_empty_trash_does_not_claim_success_after_a_backend_failure(self):
        code = """
const messages=[];let reply={ok:false,error:'Permission denied'};
const I18n={tr:text=>text};const dialog={ask:(_data,callback)=>callback(true)};
const win={app:{trashCount:1,call:(_op,_args,callback)=>callback(reply)},say:text=>messages.push(text)};
"""
        code += functions("lucidlumen/LumenWindow.qml", "win", ("emptyTrash",))
        code += "win.emptyTrash();reply={ok:true};win.emptyTrash();console.log(JSON.stringify(messages));"
        self.assertEqual(self.run_js(code), ["Permission denied", "Trash emptied"])

    def test_icon_scan_finishing_after_a_theme_change_is_retried_not_cached(self):
        code = """
let retries=0;const iconTheme={themeName:'new',pendingThemeName:'old',pendingNames:['folder'],resolved:{},queued:{},generation:1,batch:{restart:()=>retries++}};
"""
        code += functions("luciddocks/IconTheme.qml", "iconTheme", ("finishBatch",))
        code += """
iconTheme.finishBatch('folder\\t/old/folder.svg\\n');
const stale={resolved:Object.assign({},iconTheme.resolved),queued:Object.assign({},iconTheme.queued),generation:iconTheme.generation,retries};
iconTheme.pendingThemeName='new';iconTheme.finishBatch('folder\\t/new/folder.svg\\n');
console.log(JSON.stringify({stale,resolved:iconTheme.resolved,generation:iconTheme.generation}));
"""
        self.assertEqual(self.run_js(code), {"stale": {"resolved": {}, "queued": {"folder": True}, "generation": 1, "retries": 1}, "resolved": {"folder": "/new/folder.svg"}, "generation": 2})

    def test_widget_fullscreen_suppression_follows_its_monitor_not_keyboard_focus(self):
        code = """
const monitors={first:{activeWorkspace:{id:1,hasFullscreen:true}},second:{activeWorkspace:{id:2,hasFullscreen:false}}};
const Hyprland={monitorFor:screen=>monitors[screen]||null,workspaces:{values:[]},activeToplevel:{lastIpcObject:{fullscreen:2,monitor:0}}};const variants={};
"""
        code += functions("lucidwidgets/WidgetLayer.qml", "variants", ("fullscreenOnScreen",))
        code += """
const firstFocus=['first','second'].map(variants.fullscreenOnScreen);
Hyprland.activeToplevel={lastIpcObject:{fullscreen:0,monitor:1}};
const secondFocus=['first','second'].map(variants.fullscreenOnScreen);
monitors.first.activeWorkspace={id:3,hasFullscreen:false};
console.log(JSON.stringify({firstFocus,secondFocus,emptyWorkspace:variants.fullscreenOnScreen('first'),missing:variants.fullscreenOnScreen('unplugged')}));
"""
        self.assertEqual(self.run_js(code), {"firstFocus": [True, False], "secondFocus": [True, False], "emptyWorkspace": False, "missing": False})

    def test_widget_fullscreen_suppression_includes_only_the_shown_special_workspace(self):
        code = """
const monitor={activeWorkspace:{id:2,hasFullscreen:false},lastIpcObject:{specialWorkspace:{id:-4}}};
const Hyprland={monitorFor:()=>monitor,workspaces:{values:[{id:-4,hasFullscreen:true},{id:-5,hasFullscreen:false}]}};const variants={};
"""
        code += functions("lucidwidgets/WidgetLayer.qml", "variants", ("fullscreenOnScreen",))
        code += """
const shown=variants.fullscreenOnScreen('screen');
monitor.lastIpcObject.specialWorkspace={id:0};const hidden=variants.fullscreenOnScreen('screen');
monitor.lastIpcObject.specialWorkspace={id:-5};const different=variants.fullscreenOnScreen('screen');
console.log(JSON.stringify({shown,hidden,different}));
"""
        self.assertEqual(self.run_js(code), {"shown": True, "hidden": False, "different": False})

    def test_alt_release_commits_but_other_keys_and_persistent_mode_do_not(self):
        code = "const Qt={Key_Alt:1,Key_Tab:2,Key_Shift:3,ControlModifier:4,MetaModifier:8}; const selected=[]; const sw={open:true,releaseToSwitch:true,index:2,commit:i=>selected.push(i)};\n"
        code += functions("lucidswitch/Switcher.qml", "sw", ("releaseKey",))
        code += """
sw.releaseKey({key:Qt.Key_Tab,modifiers:0}); sw.releaseKey({key:Qt.Key_Shift,modifiers:0});
sw.releaseKey({key:Qt.Key_Alt,modifiers:0,isAutoRepeat:true});
sw.releaseKey({key:Qt.Key_Alt,modifiers:Qt.ControlModifier});
const event={key:Qt.Key_Alt,modifiers:0}; sw.releaseKey(event);
sw.releaseToSwitch=false; sw.releaseKey({key:Qt.Key_Alt,modifiers:0});
sw.releaseToSwitch=true; sw.open=false; sw.releaseKey({key:Qt.Key_Alt,modifiers:0});
console.log(JSON.stringify({selected,accepted:event.accepted}));
"""
        self.assertEqual(self.run_js(code), {"selected": [2], "accepted": True})

    def test_switcher_hides_before_focus_and_cancels_old_focus(self):
        code = "const calls=[]; const focusLater={address:'old',stop:()=>calls.push('stop'),restart:()=>calls.push('restart')}; const rows={get:i=>({address:'0x123'})}; const sw={open:true,releaseToSwitch:true,glide:true,count:1};\n"
        code += functions("lucidswitch/Switcher.qml", "sw", ("hide", "commit"))
        code += """
sw.commit(0);
const committed={open:sw.open,address:focusLater.address,calls:calls.slice()};
sw.hide();
console.log(JSON.stringify({committed,cancelled:focusLater.address}));
"""
        self.assertEqual(self.run_js(code), {"committed": {"open": False, "address": "0x123", "calls": ["stop", "restart"]}, "cancelled": ""})

    def test_switcher_does_not_focus_closed_target_or_steal_focus_from_reopened_menu(self):
        code = "const commands=[]; const Hyprland={dispatch:cmd=>commands.push(cmd)}; const focusLater={address:'0x123'}; let target={workspace:{},lastIpcObject:{mapped:true}}; const sw={open:false,toplevelOf:()=>target};\n"
        code += functions("lucidswitch/Switcher.qml", "sw", ("focusSelected",))
        code += """
sw.focusSelected();
focusLater.address='0x123'; sw.open=true; sw.focusSelected();
focusLater.address='0x123'; sw.open=false; target=null; sw.focusSelected();
focusLater.address='0x123'; target={workspace:{},lastIpcObject:{mapped:false}}; sw.focusSelected();
console.log(JSON.stringify(commands));
"""
        self.assertEqual(self.run_js(code), ['hl.dsp.focus({ window = "address:0x123" })'])

    def test_switcher_preserves_chosen_window_during_late_history_refresh(self):
        code = """
let items=[{address:'current'},{address:'other'},{address:'third'}];
const rows={get:i=>items[i],get count(){return items.length;},move:(from,to,n)=>items.splice(to,0,...items.splice(from,n))};
const sw={count:3,index:1,originAddress:'current',openedBack:false,moved:false,ranked:()=>['current','third','other']};
// Losing application focus to the switcher used to reset selection here.
const Hyprland={activeToplevel:null};
"""
        code += functions("lucidswitch/Switcher.qml", "sw", ("rowOf", "selected", "startIndex", "reorder"))
        code += "sw.reorder(); console.log(JSON.stringify({selected:sw.selected(),order:items.map(x=>x.address)}));"
        self.assertEqual(self.run_js(code), {"selected": "other", "order": ["current", "third", "other"]})

    def test_switcher_cycles_from_captured_origin_even_if_rank_is_stale(self):
        code = "const rows={get:i=>({address:['other','current','third'][i]}),count:3}; const sw={count:3,originAddress:'current',openedBack:false};\n"
        code += functions("lucidswitch/Switcher.qml", "sw", ("rowOf", "startIndex"))
        code += "const forward=sw.startIndex();sw.openedBack=true;console.log(JSON.stringify([forward,sw.startIndex()]));"
        self.assertEqual(self.run_js(code), [2, 0])

    def test_switcher_reopen_keeps_pending_destination_as_origin(self):
        code = """
const items=[];
const rows={clear:()=>items.splice(0),append:x=>items.push(x),get:i=>items[i],get count(){return items.length;}};
const focusLater={address:'0xbbb',stop:()=>{},restart:()=>{}};
const Hyprland={activeToplevel:{address:'aaa'},refreshToplevels:()=>{}};
const Monitors={windows:[{address:'aaa'},{address:'bbb'},{address:'ccc'}]};
const Qt={point:(x,y)=>({x,y})},view={},settle={restart:()=>{}},cardJelly={kickAfter:()=>{}},card={height:100};
const Theme={dp:x=>x,durFastEffects:100};
const sw={get count(){return items.length;},ranked:()=>['0xaaa','0xbbb','0xccc'],toplevelOf:a=>Monitors.windows.find(t=>'0x'+t.address===a)};
"""
        code += functions("lucidswitch/Switcher.qml", "sw", ("norm", "addr", "rowOf", "startIndex", "show"))
        code += "sw.show(false,true);console.log(JSON.stringify({origin:sw.originAddress,selected:rows.get(sw.index).address}));"
        self.assertEqual(self.run_js(code), {"origin": "0xbbb", "selected": "0xaaa"})

    def test_switcher_waits_for_overlay_to_disappear_before_dispatch(self):
        code = """
const commands=[];let retries=0;
const Hyprland={dispatch:cmd=>commands.push(cmd)};
const focusLater={address:'0xbbb',restart:()=>retries++};
const sw={open:false,visible:true,toplevelOf:()=>({workspace:{}})};
"""
        code += functions("lucidswitch/Switcher.qml", "sw", ("focusSelected",))
        code += """
sw.focusSelected();
const waiting={address:focusLater.address,commands:commands.length,retries};
sw.visible=false;sw.focusSelected();
console.log(JSON.stringify({waiting,commands,address:focusLater.address}));
"""
        self.assertEqual(self.run_js(code), {
            "waiting": {"address": "0xbbb", "commands": 0, "retries": 1},
            "commands": ['hl.dsp.focus({ window = "address:0xbbb" })'], "address": ""})
