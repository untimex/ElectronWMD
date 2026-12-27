// macOS arm64, ElectronWMD 0.5.3-1.6.1 untimex.5. Run on an unpacked copy.
// node apply-netmd.cjs /path/to/EWMD-35ELK-PCM-JIS2.app
const fs = require('node:fs')
const path = require('node:path')
const { createHash } = require('node:crypto')
const hash = s => createHash('sha256').update(s).digest('hex')
const before = 'c7a90d2fe1e9aa498dce2f0a8106e91dd592eff452a7080b9b00e79d6fc3958c'
const after = '95a2c35dd2fa4f229f75193db5acd40040a02e838d68f76be0132aba386b9634'
const methods = `    // macOS NetMD: configure a recognized recorder before node-usb builds its WebUSB interface.
    pendingNetMD = new WeakMap();
    async getWebDevice(device) {
        const { idVendor, idProduct } = device.deviceDescriptor;
        const matches = d => d.vendorId === idVendor && (d.deviceId ?? d.productId) === idProduct;
        if (process.platform !== "darwin" || !netmd_js_1.DevicesIds.some(matches)) {
            return super.getWebDevice(device);
        }
        // Hotplug and a Connect click can enumerate the same device concurrently.
        const pending = this.pendingNetMD.get(device);
        if (pending) return pending;
        const task = Promise.resolve().then(async () => {
            if (!device.configDescriptor && !device.interfaces) {
                const shared = himd_js_1.DevicesIds.some(matches) || networkwm_js_1.DeviceIds.some(matches);
                // A shared USB ID can also identify mass storage. Require a vendor-specific interface.
                if (shared && !device.allConfigDescriptors.some(conf =>
                    conf.bConfigurationValue === 1 && conf.interfaces.some(alts =>
                        alts.some(alt => alt.bInterfaceNumber === 0 && alt.bInterfaceClass === 255)))) {
                    return super.getWebDevice(device);
                }
                const timeout = device.timeout;
                device.open(false);
                try {
                    device.timeout = 3000;
                    if (!device.configDescriptor) {
                        await new Promise((resolve, reject) =>
                            device.setConfiguration(1, err => err ? reject(err) : resolve()));
                        if (!device.configDescriptor) throw new Error("No active USB configuration after selection");
                        this.knownDevices.delete(device);
                        console.info("[NetMD] Enabled configuration 1", idVendor, idProduct);
                    }
                } finally {
                    device.timeout = timeout;
                    device.close();
                }
            }
            return super.getWebDevice(device);
        });
        this.pendingNetMD.set(device, task);
        try {
            return await task;
        } catch (error) {
            // A busy or unplugged device must not abort enumeration of other devices.
            console.warn("[NetMD] USB discovery failed", idVendor, idProduct, error);
            return undefined;
        } finally {
            this.pendingNetMD.delete(device);
        }
    }
`

if (!process.argv[2]) throw Error('Supply an unpacked copy of the untimex.5 app')
const file = path.resolve(process.argv[2], 'Contents/Resources/app/dist/wusb-interop.js')
const source = fs.readFileSync(file, 'utf8')
if (hash(source) === after) {
  console.log('NetMD discovery patch already installed.')
} else {
  if (hash(source) !== before) throw Error('Unexpected USB bridge. Start with the untimex.5 release.')
  const start = source.indexOf('    // LAM-Z05 macOS')
  const end = source.indexOf('    addKnownDevice(', start)
  if (start < 0 || end < start) throw Error('Cannot locate the legacy patch')
  const output = source.slice(0, start) + methods + source.slice(end)
  if (hash(output) !== after) throw Error('USB bridge output hash mismatch')
  fs.writeFileSync(file, output)
  console.log('NetMD discovery patch applied. Re-sign the app before use.')
}
