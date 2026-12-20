// Hazel relay server. Phones that can't reach each other directly connect through this.
// It only passes along end-to-end encrypted bytes; it cannot read messages, photos or calls.
const DHT = require('hyperdht')
const { Server: Relay } = require('blind-relay')
const fs = require('fs')
const path = require('path')

const keyFile = path.join(__dirname, 'relay-key.json')
let seed
try { seed = Buffer.from(JSON.parse(fs.readFileSync(keyFile)).seed, 'hex') } catch {
  seed = require('crypto').randomBytes(32)
  fs.writeFileSync(keyFile, JSON.stringify({ seed: seed.toString('hex') }), { mode: 0o600 })
}

async function main (opts = {}) {
  const dht = new DHT(opts.dht || {})
  const keyPair = DHT.keyPair(seed)
  const relay = new Relay({ createStream: (o) => dht.createRawStream({ ...o, framed: true }) })
  const server = dht.createServer({ shareLocalAddress: false }, (conn) => {
    conn.on('error', () => {})
    const session = relay.accept(conn, { id: conn.remotePublicKey })
    session.on('error', () => {})
  })
  await server.listen(keyPair)
  const key = keyPair.publicKey.toString('hex')
  if (!opts.quiet) {
    console.log('')
    console.log('  Hazel relay is running.')
    console.log('  Your relay key (paste this into Hazel > Control centre > Relay server):')
    console.log('')
    console.log('  ' + key)
    console.log('')
  }
  return { dht, server, relay, key }
}

if (require.main === module && process.argv[2] === '--key') console.log(DHT.keyPair(seed).publicKey.toString('hex'))
else if (require.main === module) main().catch((e) => { console.error(e); process.exit(1) })
module.exports = main
