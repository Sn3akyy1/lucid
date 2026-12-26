"""Exercise close-event ordering and the actual preview Loader offscreen."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
NODE = shutil.which("node")
QMLTEST = Path("/usr/lib/qt6/bin/qmltestrunner")


def functions(file, receiver, names):
    text = (ROOT / file).read_text()
    found = {m[1]: m[2] for m in re.finditer(r"^    function (\w+)(\([^\n]*\) \{.*?^    \})", text, re.M | re.S)}
    return "\n".join(receiver + "." + name + " = function" + found[name] + ";" for name in names)


@unittest.skipUnless(NODE, "Node is required")
class PreviewCloseOrdering(unittest.TestCase):
    def test_closed_target_is_rejected_before_models_refresh_and_address_reuse_recovers(self):
        code = "const root={closed:{}};\n"
        code += functions("PreviewSources.qml", "root", ("normalize", "isClosed", "close", "opened", "source"))
        code += '''
const old={address:'0xa',wayland:{id:'old'},lastIpcObject:{mapped:true}};
const initial=root.source(old,true);root.close('a');
const closed=root.source(old,true);const hidden=root.source(old,false);
root.opened('0xa');const fresh={address:'0xa',wayland:{id:'new'},lastIpcObject:{mapped:true}};
const reopened=root.source(fresh,true);
const unmapped=root.source({...fresh,lastIpcObject:{mapped:false}},true);
const x11=root.source({address:'0xb',wayland:null,lastIpcObject:{mapped:true}},true);
console.log(JSON.stringify({initial,closed,hidden,reopened,unmapped,x11}));
'''
        result = subprocess.run([NODE, "-e", code], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), {"initial": {"id": "old"}, "closed": None, "hidden": None,
                         "reopened": {"id": "new"}, "unmapped": None, "x11": None})

    def test_close_cancels_pending_focus_and_prunes_even_when_overlay_is_hidden(self):
        code = '''const deferred=[];const removed=[];
const Qt={callLater:f=>deferred.push(f)};
const PreviewSources={closed:{},isClosed(a){return this.closed[a]===true},close(a){this.closed[a]=true}};
const focusLater={address:'0xa',stopped:false,stop(){this.stopped=true}};
const all=[{address:'0xa'},{address:'0xb'}];const Monitors={windows:all};
const model=[{address:'0xa'},{address:'0xb'}];
const rows={get count(){return model.length},get:i=>model[i],remove(i){removed.push(model[i].address);model.splice(i,1)}};
const sw={index:0,visible:false,open:false,stamps:{'0xa':1},addr:t=>t.address,
selected:()=>model[sw.index]?.address,rowOf:a=>model.findIndex(t=>t.address===a)};
'''
        code += functions("lucidswitch/Switcher.qml", "sw", ("norm", "windowClosed", "prune"))
        code += '''sw.windowClosed('a');
const before=model.map(t=>t.address);deferred.forEach(f=>f());
console.log(JSON.stringify({before,after:model.map(t=>t.address),focus:focusLater.address,stopped:focusLater.stopped,closed:PreviewSources.isClosed('0xa'),stamp:sw.stamps['0xa']||null,index:sw.index}));'''
        result = subprocess.run([NODE, "-e", code], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), {"before": ["0xa", "0xb"], "after": ["0xb"], "focus": "",
                         "stopped": True, "closed": True, "stamp": None, "index": 0})


@unittest.skipUnless(QMLTEST.exists(), "Qt QML test runner is required")
class PreviewLoaderLifecycle(unittest.TestCase):
    def test_native_view_lifetime_is_limited_to_an_open_valid_source(self):
        with tempfile.TemporaryDirectory(prefix="lucid-preview-lifetime-") as directory:
            folder = Path(directory)
            features = folder / "features"
            mocks = features / "mocks"
            mocks.mkdir(parents=True)
            view = (ROOT / "WindowPreview.qml").read_text().replace('import Quickshell.Wayland', 'import "mocks"').replace('ScreencopyView {', 'MockScreencopyView {')
            (features / "WindowPreview.qml").write_text(view)
            guard = (ROOT / "PreviewSources.qml").read_text()
            guard = guard[:guard.index('    Connections {')] + '}\n'
            guard = guard.replace('import Quickshell\n', '').replace('import Quickshell.Hyprland\n', '').replace('Singleton {', 'QtObject {', 1)
            (features / "PreviewSources.qml").write_text(guard)
            (features / "qmldir").write_text('singleton PreviewSources 1.0 PreviewSources.qml\nWindowPreview 1.0 WindowPreview.qml\n')
            (mocks / "Stats.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { property int alive: 0; property int created: 0 }\n')
            (mocks / "qmldir").write_text('singleton Stats 1.0 Stats.qml\nMockScreencopyView 1.0 MockScreencopyView.qml\n')
            (mocks / "MockScreencopyView.qml").write_text('''import QtQuick
Item {
 property var captureSource: null
 property bool live: false
 property bool hasContent: true
 property size constraintSize: Qt.size(0,0)
 implicitWidth: 200
 implicitHeight: 120
 Component.onCompleted: { Stats.alive++; Stats.created++; }
 Component.onDestruction: Stats.alive--
}
''')
            (folder / "tst_lifetime.qml").write_text('''import QtQuick
import QtTest
import "features" as Features
import "features/mocks" as Mocks
TestCase {
 name: "WindowPreviewLifetime"
 when: windowShown
 visible: true
 width: 300; height: 200
 Component { id: source; QtObject { property string address: "0xa"; property var wayland: QtObject {}; property var lastIpcObject: ({mapped:true}) } }
 Component { id: preview; Features.WindowPreview { width:200; height:120; capturing:true; live:true } }
 Component { id: autoPreview; Features.WindowPreview { constraintSize:Qt.size(200,120); capturing:true } }
 function init() { Features.PreviewSources.closed={}; Mocks.Stats.created=0; compare(Mocks.Stats.alive,0); }
 function test_hide_releases_view_while_overlay_still_visible() {
  const target=createTemporaryObject(source,testCase);verify(target);
  const view=createTemporaryObject(preview,testCase,{toplevel:target});verify(view);
  tryCompare(Mocks.Stats,"alive",1);view.capturing=false;
  tryCompare(Mocks.Stats,"alive",0);verify(view.visible);
  view.capturing=true;tryCompare(Mocks.Stats,"alive",1);compare(Mocks.Stats.created,2);
  view.capturing=false;tryCompare(Mocks.Stats,"alive",0);
 }
 function test_close_before_model_removal_blocks_recapture() {
  const target=createTemporaryObject(source,testCase);const view=createTemporaryObject(preview,testCase,{toplevel:target});
  tryCompare(Mocks.Stats,"alive",1);Features.PreviewSources.close("a");
  tryCompare(Mocks.Stats,"alive",0);verify(target.wayland!==null);
  view.capturing=false;view.capturing=true;wait(0);compare(Mocks.Stats.alive,0);
  Features.PreviewSources.opened("a");tryCompare(Mocks.Stats,"alive",1);
  view.capturing=false;tryCompare(Mocks.Stats,"alive",0);
 }
 function test_unmapped_source_releases_view() {
  const target=createTemporaryObject(source,testCase);const view=createTemporaryObject(preview,testCase,{toplevel:target});
  tryCompare(Mocks.Stats,"alive",1);target.lastIpcObject={mapped:false};
  tryCompare(Mocks.Stats,"alive",0);
 }
 function test_workspace_implicit_size_does_not_loop() {
  const target=createTemporaryObject(source,testCase);const view=createTemporaryObject(autoPreview,testCase,{toplevel:target});
  tryCompare(Mocks.Stats,"alive",1);compare(view.width,200);compare(view.height,120);
  view.capturing=false;tryCompare(Mocks.Stats,"alive",0);
 }
 id: testCase
}
''')
            runtime = folder / "runtime"
            runtime.mkdir(mode=0o700)
            env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", XDG_RUNTIME_DIR=str(runtime), XDG_CACHE_HOME=str(folder / "cache"))
            result = subprocess.run([str(QMLTEST), "-input", str(folder)], capture_output=True, text=True, env=env, timeout=20)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn("Binding loop", result.stderr)
