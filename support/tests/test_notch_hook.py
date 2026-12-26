"""Validate dynamic layout, connection ownership and the real local protocol."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[2]
NODE = shutil.which("node")
QS = shutil.which("qs")


def functions():
    source = (ROOT / "NotchHook.qml").read_text()
    result = re.finditer(r"^    function (\w+)(\([^\n]*\) \{.*?^    \})", source, re.M | re.S)
    return "\n".join("hook." + m[1] + " = function" + m[2] + ";" for m in result)


@unittest.skipUnless(NODE, "Node is required")
class NotchLogic(unittest.TestCase):
    def run_js(self, code):
        prefix = "const hook={entries:[],peers:[],serial:0};\n" + functions()
        result = subprocess.run([NODE, "-e", prefix + "\n" + code], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def test_empty_hook_does_not_change_or_mutate_layout(self):
        result = self.run_js('''const groups={left:['workspaces'],center:['clock'],right:['notifications','power']};
const output=hook.project(groups,[]);output.right.push('changed');
console.log(JSON.stringify({original:groups.right,entries:hook.entries,connections:hook.peers.length}));''')
        self.assertEqual(result, {"original": ["notifications", "power"], "entries": [], "connections": 0})

    def test_anchors_zones_indexes_and_multiple_after_slots(self):
        result = self.run_js('''const groups={left:['workspaces'],center:['clock'],right:['notifications','power']};
const rows=[{key:'a',zone:'center',index:-1,after:'notifications'},
{key:'b',zone:'right',index:-1,after:'notifications'},
{key:'c',zone:'left',index:0},{key:'d',zone:'center',index:0,after:'missing'}];
console.log(JSON.stringify(hook.project(groups,rows)));''')
        self.assertEqual(result, {"left": ["c", "workspaces"], "center": ["d", "clock"], "right": ["notifications", "a", "b", "power"]})

    def test_connection_ownership_update_and_disconnect_cleanup(self):
        result = self.run_js('''const a={notchOwner:'a'},b={notchOwner:'b'};hook.peers=[a,b];
hook.run(a,'open',{id:'same',text:'A',after:'notifications'});hook.run(b,'open',{id:'same',text:'B'});
hook.run(a,'update',{id:'same',text:'Changed',progress:.5});
const updated=hook.entries[0];hook.leave(a);
console.log(JSON.stringify({updated:updated.text,anchor:updated.after,left:hook.entries.map(x=>x.text),owners:hook.peers.map(x=>x.notchOwner)}));''')
        self.assertEqual(result, {"updated": "Changed", "anchor": "notifications", "left": ["B"], "owners": ["b"]})

    def test_update_cannot_reach_another_connection_and_open_is_idempotent(self):
        result = self.run_js('''const a={notchOwner:'a'},b={notchOwner:'b'};
hook.run(a,'open',{id:'x',text:'first'});hook.run(a,'open',{id:'x',text:'second'});
let blocked=false;try{hook.run(b,'update',{id:'x',text:'steal'})}catch(e){blocked=true}
console.log(JSON.stringify({count:hook.entries.length,text:hook.entries[0].text,blocked}));''')
        self.assertEqual(result, {"count": 1, "text": "second", "blocked": True})

    def test_invalid_fields_and_limits_are_rejected(self):
        result = self.run_js('''const bad=[{id:'../x'},{id:'x',zone:'somewhere'},{id:'x',before:'clock',after:'power'},
{id:'x',progress:2},{id:'x',width:601},{id:'x',index:-2},{id:'x',exec:'run'}, {id:'x',text:'line\\nbreak'}];
const rejected=bad.map(a=>{try{hook.validate(a,null);return false}catch(e){return true}});
const p={notchOwner:'a'};for(let i=0;i<8;i++)hook.run(p,'open',{id:String(i)});
let limited=false;try{hook.run(p,'open',{id:'ninth'})}catch(e){limited=true}
console.log(JSON.stringify({rejected,limited,count:hook.entries.length}));''')
        self.assertEqual(result, {"rejected": [True] * 8, "limited": True, "count": 8})

    def test_screen_filter_and_click_only_reach_owner(self):
        result = self.run_js('''const delivered=[];hook.send=(p,m)=>delivered.push([p.notchOwner,m]);
const a={notchOwner:'a'},b={notchOwner:'b'};hook.peers=[a,b];
hook.run(a,'open',{id:'main'});hook.run(b,'open',{id:'other',screen:'HDMI-A-1'});
const main=hook.rowsFor('eDP-1',true).map(r=>r.id),external=hook.rowsFor('HDMI-A-1',false).map(r=>r.id);
hook.clicked(hook.entries[1].key,'left');hook.run(b,'update',{id:'other',enabled:false});hook.clicked(hook.entries[1].key,'right');
console.log(JSON.stringify({main,external,delivered}));''')
        self.assertEqual(result, {"main": ["main"], "external": ["other"], "delivered": [["b", {"event": "click", "id": "other", "button": "left"}]]})

    def test_protocol_errors_do_not_remove_existing_notches(self):
        result = self.run_js('''const replies=[];hook.send=(p,m)=>replies.push(m);const p={notchOwner:'a'};
hook.handle(p,'bad json');hook.handle(p,JSON.stringify({rid:7,op:'open',args:{id:'valid'}}));
hook.handle(p,JSON.stringify({op:'update',args:{id:'valid',width:-3}}));
console.log(JSON.stringify({ok:replies.map(r=>r.ok),rid:replies[1].rid,count:hook.entries.length}));''')
        self.assertEqual(result, {"ok": [False, True, False], "rid": 7, "count": 1})


@unittest.skipUnless(QS, "Quickshell is required")
class NotchSocket(unittest.TestCase):
    def test_real_socket_protocol_and_disconnect_cleanup_without_a_bar(self):
        with tempfile.TemporaryDirectory(prefix="lucid-notch-socket-") as directory:
            root = Path(directory)
            runtime = root / "runtime"
            runtime.mkdir(mode=0o700)
            shutil.copy2(ROOT / "NotchHook.qml", root / "NotchHook.qml")
            (root / "shell.qml").write_text('''import QtQuick
import Quickshell
ShellRoot {
 Component.onCompleted: { void NotchHook.path; }
 Connections { target: NotchHook; function onEntriesChanged() { console.info("NOTCH_COUNT",NotchHook.entries.length); } }
 Timer { interval:15000; running:true; onTriggered:Qt.quit() }
}
''')
            environment = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", XDG_RUNTIME_DIR=str(runtime), XDG_CACHE_HOME=str(root / "cache"), HOME=str(root / "home"), XDG_CONFIG_HOME=str(root / "home/.config"))
            log = (root / "server.log").open("w+")
            proc = subprocess.Popen([QS, "-p", str(root / "shell.qml")], env=environment, stdout=log, stderr=subprocess.STDOUT)
            clients = []
            try:
                path = runtime / "lucid-notch.sock"
                until = time.monotonic() + 5
                while not path.exists() and time.monotonic() < until and proc.poll() is None:
                    time.sleep(.02)
                self.assertTrue(path.exists(), (root / "server.log").read_text())
                client = socket.socket(socket.AF_UNIX)
                client.settimeout(3)
                client.connect(str(path))
                clients.append(client)
                stream = client.makefile("r", encoding="utf-8")
                self.assertEqual(json.loads(stream.readline()), {"event": "ready", "version": 1})
                request = json.dumps({"rid": 9, "op": "open", "args": {"id": "test", "after": "notifications"}}) + "\n"
                client.sendall(request[:12].encode())
                client.sendall(request[12:].encode())
                response = json.loads(stream.readline())
                self.assertTrue(response["ok"])
                self.assertEqual(response["rid"], 9)
                client.sendall(b'{"op":"update","args":{"id":"test","text":"updated"}}\n')
                self.assertTrue(json.loads(stream.readline())["ok"])
                stream.close()
                client.close()
                until = time.monotonic() + 3
                while time.monotonic() < until:
                    text = (root / "server.log").read_text()
                    if text.rfind("NOTCH_COUNT 0") > text.rfind("NOTCH_COUNT 1") >= 0:
                        break
                    time.sleep(.02)
                self.assertIn("NOTCH_COUNT 1", text)
                self.assertGreater(text.rfind("NOTCH_COUNT 0"), text.rfind("NOTCH_COUNT 1"))
                self.assertNotIn("TypeError", text)
            finally:
                for client in clients:
                    client.close()
                if proc.poll() is None:
                    proc.terminate()
                    proc.wait(timeout=5)
                log.close()
