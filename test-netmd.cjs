// Run with the app's own Electron binary in Node mode on macOS.
// Only fake USB devices are used. No physical disc is accessed.
const assert = require('node:assert/strict')
const path = require('node:path')
const { createRequire } = require('node:module')
if (!process.argv[2] || process.platform !== 'darwin') throw Error('Supply a patched .app on macOS')
const app = createRequire(path.resolve(process.argv[2], 'Contents/Resources/app/package.json'))
const { WebUSBInterop } = app('./dist/wusb-interop')
const { WebUSB } = app('usb')
const ids = app('netmd-js').DevicesIds
const himd = app('himd-js').DevicesIds
const nw = app('networkwm-js').DeviceIds
const original = WebUSB.prototype.getWebDevice
WebUSB.prototype.getWebDevice = async device => device

function stub({ vendorId, deviceId, productId }, cls = 255) {
  return {
    deviceDescriptor: { idVendor: vendorId, idProduct: deviceId ?? productId },
    timeout: 245,
    events: [],
    allConfigDescriptors: [{
      bConfigurationValue: 1,
      interfaces: [[{ bInterfaceNumber: 0, bInterfaceClass: cls }]]
    }],
    open(defaultConfig) {
      assert.equal(defaultConfig, false)
      this.events.push('open')
      this.interfaces = []
    },
    setConfiguration(value, cb) {
      assert.equal(value, 1)
      this.events.push('set')
      setImmediate(() => {
        if (!this.error) this.configDescriptor = { bConfigurationValue: value }
        cb(this.error)
      })
    },
    close() {
      this.events.push('close')
      this.interfaces = undefined
    }
  }
}

async function check() {
  const bridge = new WebUSBInterop()
  for (const id of ids) {
    const d = stub(id)
    const pair = await Promise.all([bridge.getWebDevice(d), bridge.getWebDevice(d)])
    assert.equal(pair[0], d)
    assert.equal(pair[1], d)
    await bridge.getWebDevice(d)
    assert.deepEqual(d.events, ['open', 'set', 'close'])
    assert.equal(d.timeout, 245)
    const pre = stub(id)
    pre.configDescriptor = { bConfigurationValue: 1 }
    assert.equal(await bridge.getWebDevice(pre), pre)
    assert.deepEqual(pre.events, [])
  }
  const other = [{ vendorId: 1356, deviceId: 0xfffe }, { vendorId: 0, deviceId: 231 }]
  for (const id of [...himd, ...nw, ...other]) {
    const d = stub(id, 8)
    assert.equal(await bridge.getWebDevice(d), d)
    assert.deepEqual(d.events, [])
  }
  const sony = pid => ids.find(i => i.vendorId === 0x054c && i.deviceId === pid)
  const aux = stub(sony(0x008e), 0)
  const main = stub(sony(0x00e7))
  const found = await Promise.all([main, aux].map(d => bridge.getWebDevice(d)))
  assert.deepEqual(found, [main, aux])
  const d = stub(sony(0x00e7))
  for (const error of ['BUSY', 'NO_DEVICE']) {
    d.error = error
    assert.equal(await bridge.getWebDevice(d), undefined)
    assert.equal(d.interfaces, undefined)
    assert.equal(d.timeout, 245)
  }
  d.error = null
  assert.equal(await bridge.getWebDevice(d), d)
  assert.equal(d.configDescriptor.bConfigurationValue, 1)
  console.log('PASS', ids.length, 'NetMD IDs, concurrent discovery, storage guards, unplug and retry')
}

check().catch(e => {
  console.error(e)
  process.exitCode = 1
}).finally(() => { WebUSB.prototype.getWebDevice = original })
