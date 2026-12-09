import java.nio.charset.StandardCharsets
import java.util.concurrent.TimeUnit

int checkedInt(String s, int low, int high) {
    if (!(s ==~ /[+]?[0-9]+/)) throw new IllegalArgumentException('Invalid integer')
    int n = Integer.parseInt(s)
    if (n < low || n > high) throw new IllegalArgumentException('Integer out of range')
    n
}

List<Long> message(DatagramPacket packet, int count) {
    if (packet.length > 256) return null
    byte[] bytes = Arrays.copyOfRange(packet.data, packet.offset, packet.offset + packet.length)
    if (bytes.any { it < 0 }) return null
    String text = new String(bytes, StandardCharsets.US_ASCII)
    String[] tokens = text.split(' ', -1)
    if (tokens.length != count + 1 || tokens[0] != 'TIME') return null
    try {
        def result = tokens.drop(1).collect { String s ->
            if (!(s ==~ /-?[0-9]+/)) throw new IllegalArgumentException()
            Long.parseLong(s)
        }
        if (result[0] < 1) return null
        result
    } catch (IllegalArgumentException ignored) { null }
}

void server(int port) {
    DatagramSocket socket = new DatagramSocket(port)
    try {
        while (true) {
            DatagramPacket packet = new DatagramPacket(new byte[257], 257)
            socket.receive(packet)
            long t2 = System.currentTimeMillis()
            def request = message(packet, 2)
            if (request == null) continue
            long t3 = System.currentTimeMillis()
            byte[] data = "TIME ${request[0]} ${request[1]} $t2 $t3".getBytes(StandardCharsets.US_ASCII)
            socket.send(new DatagramPacket(data, data.length, packet.address, packet.port))
        }
    } finally { socket.close() }
}

void client(String host, int port, int attempts, int timeout) {
    InetAddress address = InetAddress.getByName(host)
    DatagramSocket socket = new DatagramSocket()
    socket.connect(address, port)
    int successes = 0
    BigInteger bestDelay = null
    BigInteger bestTwiceOffset = null
    try {
        for (int id = 1; id <= attempts; ++id) {
            long t1 = System.currentTimeMillis()
            byte[] request = "TIME $id $t1".getBytes(StandardCharsets.US_ASCII)
            socket.send(new DatagramPacket(request, request.length, address, port))
            long deadline = System.nanoTime() + TimeUnit.MILLISECONDS.toNanos((long) timeout)
            while (true) {
                long remaining = deadline - System.nanoTime()
                if (remaining <= 0) break
                long milliseconds = (remaining + 999999L).intdiv(1000000L)
                socket.soTimeout = (int) Math.min((long) Integer.MAX_VALUE, Math.max(1L, milliseconds))
                DatagramPacket reply = new DatagramPacket(new byte[257], 257)
                try { socket.receive(reply) }
                catch (SocketTimeoutException ignored) { break }
                catch (PortUnreachableException ignored) { break }
                long t4 = System.currentTimeMillis()
                if (System.nanoTime() > deadline) break
                if (reply.address != address || reply.port != port) continue
                def values = message(reply, 4)
                if (values == null || values[0] != id || values[1] != t1) continue
                long t2 = values[2], t3 = values[3]
                if (t3 < t2 || t4 < t1) break
                BigInteger delay = (t4.toBigInteger()-t1.toBigInteger()) - (t3.toBigInteger()-t2.toBigInteger())
                if (delay.signum() < 0) break
                BigInteger twiceOffset = (t2.toBigInteger()-t1.toBigInteger()) + (t3.toBigInteger()-t4.toBigInteger())
                ++successes
                if (bestDelay == null || delay < bestDelay) {
                    bestDelay = delay; bestTwiceOffset = twiceOffset
                }
                break
            }
        }
    } finally { socket.close() }
    if (successes == 0) println 'NO RESULT'
    else {
        println successes
        println "$bestDelay ${new BigDecimal(bestTwiceOffset).divide(new BigDecimal(2)).setScale(1).toPlainString()}"
    }
}

try {
    if (args.length == 2 && args[0] == 'server') server(checkedInt(args[1], 1, 65535))
    else if (args.length == 5 && args[0] == 'client')
        client(args[1], checkedInt(args[2], 1, 65535), checkedInt(args[3], 3, 20), checkedInt(args[4], 1, Integer.MAX_VALUE))
    else throw new IllegalArgumentException('Usage: groovy main.groovy server PORT | client HOST PORT ATTEMPTS TIMEOUT_MS')
} catch (Exception e) {
    System.err.println(e.message)
    System.exit(1)
}
