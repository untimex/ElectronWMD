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

# macOS RH1 Hi-MD Full: preserve the exact driver that passed read/write/playback.
rh1_path = Path('Contents/Resources/app/node_modules/node-mass-storage/dist/usb-mass-storage.js')
rh1_original = (app / rh1_path).read_text(encoding="utf-8")
rh1_before = '80d42b67c693a07075b6b6c041c86effb1bfdf1d4fc59eedf8cea87a8a64cdef'
rh1_after = 'b1a9bbc309411550b47f9204ff233f531e8ea51dd978f5d40bd80d96015728ce'
rh1_hash = hashlib.sha256(rh1_original.encode("utf-8")).hexdigest()
rh1_fixed = rh1_original
if rh1_hash != rh1_after:
    if rh1_hash != rh1_before:
        raise SystemExit("Unexpected Hi-MD mass-storage driver source. No changes were made.")
    rh1_patches = [
    (
        '            let result = yield this.usbDevice.transferOut(this.endpointOut, cbw);\n            release();\n            if (result.status !== "ok") {\n                throw new MassStorageError(`Result.status != \'ok\' (${result.status}) CDB 0x${cdb[0].toString(16)}`);\n            }\n            return {\n                len: result.bytesWritten,\n                expectedTag: retTag,\n            };\n        });\n    }\n    bulkTrasferIn(length) {\n        return __awaiter(this, void 0, void 0, function* () {\n            const release = yield this.driverMutex.acquire();\n            let result;\n            result = yield this.usbDevice.transferIn(this.endpointIn, length);\n            if (!result) {\n                throw new MassStorageError("Cannot bulk read in");\n            }\n            if (result.status === "stall") {\n                try {\n                    yield this.usbDevice.clearHalt("in", this.endpointIn);\n                }\n                catch (ex) { }\n                release();\n                return { status: \'stall\', data: null };\n            }\n            release();\n            if (result.status !== "ok") {\n                throw new MassStorageError(`Bulk read in status != \'ok\' (${result.status})`);\n            }\n            const data = new Uint8Array(result.data.buffer);\n            return { status: \'ok\', data };\n        });\n    }\n    _getStatus(expectedTag) {\n        return __awaiter(this, void 0, void 0, function* () {\n            const status = yield this.getMassStorageStatus(expectedTag);\n            if (status === -2) {\n                yield this.getSense();\n            }\n            if (status === -1)\n                throw new MassStorageError("Command IN fail!");\n            return status;\n        });\n    }\n    sendCommandInGetResult(cdb, length, canStall = false, cdbLength) {\n        return __awaiter(this, void 0, void 0, function* () {\n            let status;\n            let bulkReadResult;\n            do {\n                const { expectedTag } = yield this.sendMassStorageInCommand(cdb, length, cdbLength);\n                if (length > 0) {\n                    bulkReadResult = yield this.bulkTrasferIn(length);\n                }\n                else {\n                    bulkReadResult = { status: \'ok\', data: new Uint8Array() };\n                }\n                status = yield this._getStatus(expectedTag);\n            } while (bulkReadResult.status === \'stall\' && canStall);\n            if (bulkReadResult.status !== \'ok\') {\n                throw new MassStorageError(`Command IN fail - status != \'ok\' (${bulkReadResult.status})`);\n            }\n            return { result: bulkReadResult.data, status };\n        });\n    }\n    sendCommandOutGetResult(cdb, data, cdbLength) {\n        return __awaiter(this, void 0, void 0, function* () {\n            const { expectedTag } = yield this.sendMassStorageOutCommand(cdb, data.length, cdbLength);\n            const release = yield this.driverMutex.acquire();\n            const result = yield this.usbDevice.transferOut(this.endpointOut, data);\n            release();\n            const status = yield this._getStatus(expectedTag);\n            return { result, status };\n        });\n    }\n    getSense() {\n        return __awaiter(this, void 0, void 0, function* () {\n            const result = yield this.sendCommandInGetResult(new Uint8Array([0x03, 0x00, 0x00, 0x00, 0x12]), 0x12);\n            if (result.result[0] !== 0x70 && result.result[0] !== 0x71) {\n                throw new MassStorageError("No SENSE data!");\n            }\n            else {\n                // console.log(`[MSC]: Sense: ${(result.result[2] & 0xF).toString(16)} ${result.result[12].toString(16)} ${result.result[13].toString(16)}`);\n            }\n            return result;\n        });\n    }\n    getMassStorageStatus(expectedTag) {\n        return __awaiter(this, void 0, void 0, function* () {\n            let result;\n            do {\n                result = yield this.bulkTrasferIn(13);\n            } while (result.status === \'stall\');\n            const csw = deserializeCSW(result.data);\n            // In theory we also should check dCSWDataResidue.  But lots of devices\n            // set it wrongly.\n            if (csw.dCSWTag !== expectedTag) {\n                throw new MassStorageError(`Got a different tag! (${csw.dCSWTag} != ${expectedTag})`);\n            }\n            if (csw.bCSWStatus === 1) {\n                return -2; // request get sense\n            }\n            else if (csw.bCSWStatus !== 0) {\n                return -1;\n            }\n            else {\n                return 0;\n            }\n        });\n    }\n    init() {\n        return __awaiter(this, void 0, void 0, function* () {\n            //await this.usbDevice.reset();\n            yield this.usbDevice.claimInterface(0);\n            for (let endpoint of this.usbDevice.configuration.interfaces[0].alternate.endpoints) {\n                if (endpoint.type !== \'bulk\')\n                    continue;\n                if (endpoint.direction === \'in\') {\n                    this.endpointIn = endpoint.endpointNumber;\n                }\n                else if (endpoint.direction === \'out\') {\n                    this.endpointOut = endpoint.endpointNumber;\n                }\n            }\n            if (!this.endpointIn || !this.endpointOut)\n                throw new Error("Failed to find bulk I/O endpoints of device");\n            this.lun = yield this.getMaxLun();\n        });\n    }\n    // Bulk-Only Mass Storage Reset\n    runBOMSR() {\n        return __awaiter(this, void 0, void 0, function* () {\n            const release = yield this.driverMutex.acquire();\n            yield this.usbDevice.controlTransferIn({\n                requestType: \'class\',\n                recipient: \'interface\',\n                index: 0,\n                value: 0,\n                request: 0xFF,\n            }, 1);\n            release();\n',
        '            this.rh1DiagCommand = { opcode: cdb[0], tag: retTag, length: dataLength, direction };\n            console.log(`[RH1 USB] CBW opcode=0x${cdb[0].toString(16)} tag=${retTag} length=${dataLength} direction=${direction === 0x80 ? "IN" : "OUT"}`);\n            let result = yield this.usbDevice.transferOut(this.endpointOut, cbw);\n            release();\n            if (result.status !== "ok") {\n                throw new MassStorageError(`Result.status != \'ok\' (${result.status}) CDB 0x${cdb[0].toString(16)}`);\n            }\n            return {\n                len: result.bytesWritten,\n                expectedTag: retTag,\n            };\n        });\n    }\n    bulkTrasferIn(length) {\n        return __awaiter(this, void 0, void 0, function* () {\n            const release = yield this.driverMutex.acquire();\n            // Keep the SCSI request unchanged; only align the host receive buffer.\n            const packetSize = this.rh1BulkInPacketSize;\n            const requested = packetSize ? Math.ceil(length / packetSize) * packetSize : length;\n            let result;\n            try {\n                result = yield this.usbDevice.transferIn(this.endpointIn, requested);\n            }\n            catch (error) {\n                release();\n                throw error;\n            }\n            console.log(`[RH1 USB] Bulk IN endpoint=${this.endpointIn} expected=${length} requested=${requested} status=${result?.status} actual=${result?.data?.byteLength ?? "unavailable"}`);\n            if (!result) {\n                release();\n                throw new MassStorageError("Cannot bulk read in");\n            }\n            if (result.status === "stall") {\n                try {\n                    yield this.usbDevice.clearHalt("in", this.endpointIn);\n                }\n                catch (ex) { }\n                release();\n                return { status: \'stall\', data: null };\n            }\n            release();\n            if (result.status !== "ok") {\n                const cmd = this.rh1DiagCommand;\n                throw new MassStorageError(`Bulk read in status != \'ok\' (${result.status}); SCSI opcode=0x${cmd?.opcode?.toString(16) ?? "unknown"}, tag=${cmd?.tag}, commandDataLength=${cmd?.length}, Bulk IN length=${length}, endpoint=${this.endpointIn}`);\n            }\n            if (!result.data) throw new MassStorageError("Bulk IN returned no data");\n            const data = new Uint8Array(result.data.buffer, result.data.byteOffset, result.data.byteLength);\n            if (!packetSize || data.length <= length) return { status: \'ok\', data };\n\n            const command = this.rh1DiagCommand;\n            const firstExtraByte = data.subarray(length).findIndex(byte => byte !== 0);\n            const isInquiry = command?.opcode === 0x12 && length === 36 &&\n                // Accept the normal direct-access or optical identification types.\n                (data[0] & 0xe0) === 0 && [0, 5, 7].includes(data[0] & 0x1f) &&\n                (data[3] & 0x0f) <= 2 && data[4] >= 31 &&\n                data.subarray(8, 36).every(byte => byte >= 0x20 && byte <= 0x7e) &&\n                String.fromCharCode(...data.subarray(8, 16)).trim() === "SONY";\n            const isStatus = length === 13 &&\n                (0, helpers_1.getLEUint32)(data, 0) === 0x53425355 &&\n                (0, helpers_1.getLEUint32)(data, 4) === command?.tag &&\n                data[12] <= 2;\n            if (data.length === requested && firstExtraByte === -1 && (isInquiry || isStatus)) {\n                console.log(`[RH1 USB] Accepted zero padding: ${data.length} USB bytes, ${length} protocol bytes`);\n                return { status: \'ok\', data: data.subarray(0, length) };\n            }\n            const opcode = command?.opcode?.toString(16) ?? "unknown";\n            const header = Buffer.from(data.subarray(0, 8)).toString("hex");\n            throw new MassStorageError(`Unexpected Bulk IN size: SCSI opcode=0x${opcode}, expected=${length}, got=${data.length}, header=${header}, firstNonZeroAfterExpected=${firstExtraByte < 0 ? "none" : length + firstExtraByte}, resetRecovery=${this.rh1ResetRecoveryDone === true}`);\n        });\n    }\n    _getStatus(expectedTag) {\n        return __awaiter(this, void 0, void 0, function* () {\n            const status = yield this.getMassStorageStatus(expectedTag);\n            if (status === -2) {\n                yield this.getSense();\n            }\n            if (status === -1)\n                throw new MassStorageError("Command IN fail!");\n            return status;\n        });\n    }\n    sendCommandInGetResult(cdb, length, canStall = false, cdbLength) {\n        return __awaiter(this, void 0, void 0, function* () {\n            let status;\n            let bulkReadResult;\n            do {\n                const { expectedTag } = yield this.sendMassStorageInCommand(cdb, length, cdbLength);\n                if (length > 0) {\n                    bulkReadResult = yield this.bulkTrasferIn(length);\n                }\n                else {\n                    bulkReadResult = { status: \'ok\', data: new Uint8Array() };\n                }\n                status = yield this._getStatus(expectedTag);\n            } while (bulkReadResult.status === \'stall\' && canStall);\n            if (bulkReadResult.status !== \'ok\') {\n                throw new MassStorageError(`Command IN fail - status != \'ok\' (${bulkReadResult.status})`);\n            }\n            return { result: bulkReadResult.data, status };\n        });\n    }\n    sendCommandOutGetResult(cdb, data, cdbLength) {\n        return __awaiter(this, void 0, void 0, function* () {\n            const { expectedTag } = yield this.sendMassStorageOutCommand(cdb, data.length, cdbLength);\n            const release = yield this.driverMutex.acquire();\n            const result = yield this.usbDevice.transferOut(this.endpointOut, data);\n            release();\n            const status = yield this._getStatus(expectedTag);\n            return { result, status };\n        });\n    }\n    getSense() {\n        return __awaiter(this, void 0, void 0, function* () {\n            const result = yield this.sendCommandInGetResult(new Uint8Array([0x03, 0x00, 0x00, 0x00, 0x12]), 0x12);\n            if (result.result[0] !== 0x70 && result.result[0] !== 0x71) {\n                throw new MassStorageError("No SENSE data!");\n            }\n            else {\n                // console.log(`[MSC]: Sense: ${(result.result[2] & 0xF).toString(16)} ${result.result[12].toString(16)} ${result.result[13].toString(16)}`);\n            }\n            return result;\n        });\n    }\n    getMassStorageStatus(expectedTag) {\n        return __awaiter(this, void 0, void 0, function* () {\n            let result;\n            do {\n                result = yield this.bulkTrasferIn(13);\n            } while (result.status === \'stall\');\n            if (this.rh1BulkInPacketSize && (result.data.length !== 13 || (0, helpers_1.getLEUint32)(result.data, 0) !== 0x53425355)) {\n                throw new MassStorageError("Invalid RH1 command status packet");\n            }\n            const csw = deserializeCSW(result.data);\n            // In theory we also should check dCSWDataResidue.  But lots of devices\n            // set it wrongly.\n            if (csw.dCSWTag !== expectedTag) {\n                throw new MassStorageError(`Got a different tag! (${csw.dCSWTag} != ${expectedTag})`);\n            }\n            if (csw.bCSWStatus === 1) {\n                return -2; // request get sense\n            }\n            else if (csw.bCSWStatus !== 0) {\n                return -1;\n            }\n            else {\n                return 0;\n            }\n        });\n    }\n    init() {\n        return __awaiter(this, void 0, void 0, function* () {\n            //await this.usbDevice.reset();\n            yield this.usbDevice.claimInterface(0);\n            for (let endpoint of this.usbDevice.configuration.interfaces[0].alternate.endpoints) {\n                if (endpoint.type !== \'bulk\')\n                    continue;\n                if (endpoint.direction === \'in\') {\n                    this.endpointIn = endpoint.endpointNumber;\n                    if (process.platform === "darwin" && this.usbDevice.vendorId === 0x054c &&\n                        this.usbDevice.productId === 0x0287 && Number.isInteger(endpoint.packetSize) &&\n                        endpoint.packetSize > 0 && endpoint.packetSize <= 1024) {\n                        this.rh1BulkInPacketSize = endpoint.packetSize;\n                        console.log(`[RH1 USB] Aligned receive buffers enabled; packet size=${endpoint.packetSize}`);\n                    }\n                }\n                else if (endpoint.direction === \'out\') {\n                    this.endpointOut = endpoint.endpointNumber;\n                }\n            }\n            if (!this.endpointIn || !this.endpointOut)\n                throw new Error("Failed to find bulk I/O endpoints of device");\n            this.lun = yield this.getMaxLun();\n        });\n    }\n    // Bulk-Only Mass Storage Reset\n    runBOMSR() {\n        return __awaiter(this, void 0, void 0, function* () {\n            const release = yield this.driverMutex.acquire();\n            const setup = { requestType: \'class\', recipient: \'interface\', index: 0, value: 0, request: 0xff };\n            try {\n                if (process.platform !== "darwin" || this.usbDevice.vendorId !== 0x054c || this.usbDevice.productId !== 0x0287) {\n                    yield this.usbDevice.controlTransferIn(setup, 1);\n                    return;\n                }\n                let phase = "reset";\n                try {\n                    const result = yield this.usbDevice.controlTransferOut(setup, new Uint8Array(0));\n                    if (result?.status !== "ok" || result.bytesWritten !== 0) {\n                        throw new Error(`status=${result?.status}, bytesWritten=${result?.bytesWritten}`);\n                    }\n                    phase = "clear halt IN";\n                    yield this.usbDevice.clearHalt("in", this.endpointIn);\n                    phase = "clear halt OUT";\n                    yield this.usbDevice.clearHalt("out", this.endpointOut);\n                    this.rh1ResetRecoveryDone = true;\n                    console.log("[RH1 USB] Bulk-Only Reset Recovery completed");\n                }\n                catch (error) {\n                    throw new MassStorageError(`RH1 USB reset recovery failed at ${phase}: ${error.message}`);\n                }\n            }\n            finally {\n                release();\n            }\n',
    ),
]
    for before, after in rh1_patches:
        rh1_fixed = replace_once(rh1_fixed, before, after)
    if hashlib.sha256(rh1_fixed.encode("utf-8")).hexdigest() != rh1_after:
        raise SystemExit("RH1 patch verification failed. No changes were made.")

if ui == original_ui and backend == original_writer and usb_fixed == usb_original and rh1_fixed == rh1_original:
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
    (candidate / rh1_path).write_text(rh1_fixed, encoding="utf-8")
    binary = candidate / "Contents/MacOS/electronwmd"
    environment = {**os.environ, "ELECTRON_RUN_AS_NODE": "1"}
    ui_check = Path(scratch) / "renderer.mjs"
    ui_check.write_text(ui, encoding="utf-8")
    for script in (ui_check, candidate / writer, candidate / usb_path, candidate / rh1_path):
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
