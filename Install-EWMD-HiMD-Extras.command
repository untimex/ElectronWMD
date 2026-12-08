#!/bin/zsh
set -eu
/usr/bin/python3 - "${1:-/Applications/electronwmd.app}" <<'PY'
from pathlib import Path
from datetime import datetime
import hashlib
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile

app = Path(sys.argv[1]).absolute()
renderer = Path("Contents/Resources/app/renderer/assets/index-DGfGbYao.js")
writer = Path("Contents/Resources/app/node_modules/himd-js/dist/himd-functions.js")
storage = "ewmd.himd.writeRecordingDate"

def replace_once(source, old, new):
    if source.count(old) != 1:
        raise SystemExit("安装停止：现有程序与预期不符，原应用未修改。")
    return source.replace(old, new, 1)

with (app / "Contents/Info.plist").open("rb") as file:
    version = plistlib.load(file)["CFBundleShortVersionString"]
if version != "0.5.3-1.6.1":
    raise SystemExit(f"安装停止：只支持你目前使用的 0.5.3-1.6.1，检测到 {version}。")

original_ui = (app / renderer).read_text(encoding="utf-8")
original_writer = (app / writer).read_text(encoding="utf-8")

def enable_parallel_encoding(source):
    start = source.index("const Nt=async function*(St){")
    end = source.index(",Et=o().main.disc", start)
    iterator = source[start:end]
    if "if(act>=4)return;" in iterator:
        return source
    iterator = replace_once(iterator, "let kt=0;", "let kt=0,act=0;")
    iterator = replace_once(iterator, "return}const Bt=St[kt]", "return}if(act>=4)return;const Bt=St[kt]")
    iterator = replace_once(iterator, "kt++,Bt.forcedEncoding", "kt++,act++,Bt.forcedEncoding")
    for old, new in (
        ("ir=await Bt.file.getForEncoding(Vt),Ft()", "ir=await Bt.file.getForEncoding(Vt),act--,Ft()"),
        ("Be+=ir.byteLength,Ft()", "Be+=ir.byteLength,act--,Ft()"),
        ("Be+=Kt.byteLength,Ft()", "Be+=Kt.byteLength,act--,Ft()"),
        ("}}Ft();let Pt=0", "}}for(let zt2=0;zt2<4;zt2++)Ft();let Pt=0"),
    ):
        iterator = replace_once(iterator, old, new)
    return source[:start] + iterator + source[end:]

ui = enable_parallel_encoding(original_ui)
backend = original_writer

# The first version stored "0" only when the user explicitly unchecked it.
# Preserve that choice; use the new default when no preference is saved.
old_default = 'localStorage.getItem("ewmd.himd.writeRecordingDate")==="1"'
new_default = 'localStorage.getItem("ewmd.himd.writeRecordingDate")!=="0"'
labels = (
    ("写入录制日期和时间", "Write recording date and time"),
    ("指定日期和时间（留空使用 Mac 当前时间）", "Custom date and time (leave blank to use the current Mac time)"),
)
if storage not in ui:
    ui = replace_once(ui, "const ConvertDialog=e=>",
        """function ewmdRecordingTime(customDate) {
        // The Hi-MD track index stores local wall-clock time as a DOS timestamp.
        const date = customDate ? new Date(customDate) : new Date();
        return {
            year: date.getFullYear() - 1900, month: date.getMonth(), day: date.getDate(),
            hour: date.getHours(), minute: date.getMinutes(), second: date.getSeconds()
        };
    }
    const ConvertDialog=e=>""")
    ui = replace_once(ui,
        "E=ServiceRegistry.netmdSpec,[p,N]=reactExports.useState([]),[pe,Be]=reactExports.useState(-1)",
        """E=ServiceRegistry.netmdSpec,
        canWriteRecordingDate=E instanceof HiMDSpec && ServiceRegistry.netmdService===window.native?.himdFullInterface,
        [writeRecordingDate,setWriteRecordingDate]=reactExports.useState(()=>localStorage.getItem("ewmd.himd.writeRecordingDate")==="1"),
        [customRecordingDate,setCustomRecordingDate]=reactExports.useState(""),
        [p,N]=reactExports.useState([]),[pe,Be]=reactExports.useState(-1)""")
    ui = replace_once(ui,
        'Ge,{enableReplayGain:cr,enableGapless:Lt}))},[t,Bt,s,Ge,p,cr,Lt])',
        '''Ge,{enableReplayGain:cr,enableGapless:Lt,
            writeRecordingDate:canWriteRecordingDate&&writeRecordingDate,
            customRecordingDate
        }))},[t,Bt,s,Ge,p,cr,Lt,canWriteRecordingDate,writeRecordingDate,customRecordingDate])''')
    ui = replace_once(ui,
        's.upload(c?{title:Ft,artist:Mt.artist,album:Mt.album}:Bt,Ot,kt,zt,gt)',
        '''s.upload(c?{title:Ft,artist:Mt.artist,album:Mt.album,
            ...(n.writeRecordingDate?{recordingTime:ewmdRecordingTime(n.customRecordingDate)}:{})
        }:Bt,Ot,kt,zt,gt)''')
    ui = replace_once(ui,
        'jsxRuntimeExports.jsx(FormControlLabel,{label:"Gapless"',
        '''canWriteRecordingDate&&jsxRuntimeExports.jsx(FormControlLabel,{
            label:"写入录制日期和时间",className:n.advancedOption,
            control:jsxRuntimeExports.jsx(Checkbox,{checked:writeRecordingDate,onChange:(_,checked)=>{
                setWriteRecordingDate(checked);
                localStorage.setItem("ewmd.himd.writeRecordingDate",checked?"1":"0");
            }})
        }),
        canWriteRecordingDate&&writeRecordingDate&&jsxRuntimeExports.jsxs("label",{
            style:{display:"flex",flexDirection:"column",gap:4,marginBottom:8},
            children:["指定日期和时间（留空使用 Mac 当前时间）",
                jsxRuntimeExports.jsx("input",{
                    type:"datetime-local",min:"1980-01-01T00:00",max:"2107-12-31T23:59",
                    value:customRecordingDate,onChange:event=>setCustomRecordingDate(event.target.value)
                })
            ]
        }),
        jsxRuntimeExports.jsx(FormControlLabel,{label:"Gapless"''')
    ui = replace_once(ui, "onClick:Ht,disabled:Nt||Ct<0||Zt,children:",
        """onClick:Ht,disabled:Nt||Ct<0||Zt||(
            canWriteRecordingDate&&writeRecordingDate&&customRecordingDate!==""&&
            !/^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}$/.test(customRecordingDate)
        )||(
            canWriteRecordingDate&&writeRecordingDate&&customRecordingDate!==""&&
            !(Number(customRecordingDate.slice(0,4))>=1980&&Number(customRecordingDate.slice(0,4))<=2107)
        ),children:""")

    # Patch only the writers used by the native Electron Hi-MD upload path.
    for name in ("uploadMP3Track", "uploadStreamingMacDependent"):
        start = backend.index(f"async function {name}(")
        end = backend.find("\nasync function ", start + 1)
        if end < 0:
            end = len(backend)
        block = backend[start:end]
        block = replace_once(block, "{ title, album, artist }", "{ title, album, artist, recordingTime }")
        block = replace_once(block, "recordingTime: himd_1.DOSTIME_NULL,",
                             "recordingTime: recordingTime ?? himd_1.DOSTIME_NULL,")
        backend = backend[:start] + block + backend[end:]

if new_default not in ui:
    ui = replace_once(ui, old_default, new_default)
for old_label, new_label in labels:
    if new_label not in ui:
        ui = replace_once(ui, old_label, new_label)
if backend.count("recordingTime: recordingTime ??") != 2:
    raise SystemExit("Could not verify both Hi-MD timestamp writers.")
usb_path = Path("Contents/Resources/app/dist/wusb-interop.js")
usb_original = (app / usb_path).read_text(encoding="utf-8")
usb_patch = '    // LAM-Z05 macOS unconfigured-device fix v1.\n    async getWebDevice(device) {\n        const descriptor = device.deviceDescriptor;\n        if (process.platform === "darwin" && descriptor.idVendor === 0x054c && descriptor.idProduct === 0x0101 && !device.configDescriptor) {\n            const openedHere = !device.interfaces;\n            const previousTimeout = device.timeout;\n            try {\n                if (openedHere) device.open(false);\n                device.timeout = 3000;\n                console.log("[LAM-Z05] No active USB configuration; selecting configuration 1");\n                await new Promise((resolve, reject) => device.setConfiguration(1, error => error ? reject(error) : resolve()));\n                console.log("[LAM-Z05] Configuration 1 enabled");\n            } catch (error) {\n                console.error("[LAM-Z05] USB configuration failed:", error);\n                throw error;\n            } finally {\n                device.timeout = previousTimeout;\n                if (openedHere && device.interfaces) device.close();\n            }\n        }\n        return super.getWebDevice(device);\n    }\n'
usb_anchor = 'class WebUSBInterop extends usb_1.WebUSB {\n'
if usb_patch in usb_original:
    usb_fixed = usb_original
else:
    if hashlib.sha256((app / usb_path).read_bytes()).hexdigest() != '654ad8b360907e3ee9023a41175f2e5f0e2eff4897e2a26fd81c1ef0d677fb19':
        raise SystemExit("Unexpected USB bridge source. No changes were made.")
    usb_fixed = replace_once(usb_original, usb_anchor, usb_anchor + usb_patch)

if ui == original_ui and backend == original_writer and usb_fixed == usb_original:
    print("All patches are already installed.")
    sys.exit(0)

# Stage and verify the complete bundle before replacing anything in Applications.
stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
backup = app.parent / "EWMD-Backups" / f"electronwmd-before-himd-extras-{stamp}.app"
with tempfile.TemporaryDirectory(prefix=".ewmd-recording-date-", dir=app.parent) as scratch:
    candidate = Path(scratch) / app.name
    subprocess.run(["/usr/bin/ditto", str(app), str(candidate)], check=True)
    (candidate / renderer).write_text(ui, encoding="utf-8")
    (candidate / writer).write_text(backend, encoding="utf-8")
    (candidate / usb_path).write_text(usb_fixed, encoding="utf-8")
    binary = candidate / "Contents/MacOS/electronwmd"
    environment = {**os.environ, "ELECTRON_RUN_AS_NODE": "1"}
    ui_check = Path(scratch) / "renderer.mjs"
    ui_check.write_text(ui, encoding="utf-8")
    for script in (ui_check, candidate / writer, candidate / usb_path):
        subprocess.run([str(binary), "--check", str(script)], env=environment, check=True)
    sign = ["/usr/bin/codesign", "--force", "--sign", "-",
            "--preserve-metadata=identifier,entitlements,flags"]
    verify = ["/usr/bin/codesign", "--verify", "--deep", "--strict", str(candidate)]
    subprocess.run([*sign, str(candidate)], check=True)
    if subprocess.run(verify, capture_output=True).returncode:
        # Some upstream archives need their nested Electron components re-signed too.
        subprocess.run([*sign, "--deep", str(candidate)], check=True)
        subprocess.run(verify, check=True)
    backup.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(app), str(backup))
    try:
        candidate.rename(app)
    except BaseException:
        shutil.move(str(backup), str(app))
        raise

print(f"已安装。原版备份：{backup}")
print("重新打开 EWMD，连接 HiMD (Full)，在 Upload Settings 中查看 Write recording date and time。")
PY
