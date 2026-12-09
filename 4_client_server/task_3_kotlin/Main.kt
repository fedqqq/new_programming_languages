import java.io.File
import java.net.ServerSocket
import java.net.Socket
import kotlin.concurrent.thread

data class Point(val x: Long, val y: Long)

fun coordinate(text: String): Long = text.toLong().also { require(it in -1000000L..1000000L) }
fun port(text: String): Int = text.toInt().also { require(it in 1..65535) }
fun fields(text: String): List<String> = text.trim().split(Regex("\\s+"))
fun cross(a: Point, b: Point, p: Point): Long = (b.x-a.x)*(p.y-a.y)-(b.y-a.y)*(p.x-a.x)

fun position(polygon: List<Point>, p: Point): String {
    for (i in polygon.indices) {
        val a = polygon[i]; val b = polygon[(i+1) % polygon.size]
        if (cross(a,b,p) == 0L && p.x in minOf(a.x,b.x)..maxOf(a.x,b.x) && p.y in minOf(a.y,b.y)..maxOf(a.y,b.y)) return "BORDER"
    }
    var inside = false
    for (i in polygon.indices) {
        val a = polygon[i]; val b = polygon[(i+1) % polygon.size]
        if ((a.y > p.y) != (b.y > p.y)) {
            val c = cross(a,b,p)
            if ((b.y > a.y && c > 0) || (b.y < a.y && c < 0)) inside = !inside
        }
    }
    return if (inside) "INSIDE" else "OUTSIDE"
}

fun loadPolygon(path: String): List<Point> {
    val lines = File(path).readLines(Charsets.UTF_8)
    require(lines.isNotEmpty())
    val n = lines[0].trim().toInt()
    require(n in 3..1000 && lines.size == n+1)
    val polygon = lines.drop(1).map {
        val parts = fields(it); require(parts.size == 2)
        Point(coordinate(parts[0]), coordinate(parts[1]))
    }
    var area = 0L
    for (i in polygon.indices) {
        val a = polygon[i]; val b = polygon[(i+1) % n]
        require(a != b)
        area += a.x*b.y-a.y*b.x
    }
    require(area != 0L)
    return polygon
}

fun serve(socket: Socket, polygon: List<Point>) {
    socket.use { s ->
        val input = s.getInputStream().bufferedReader(Charsets.UTF_8)
        val output = s.getOutputStream().bufferedWriter(Charsets.UTF_8)
        while (true) {
            val line = input.readLine() ?: break
            val reply = if (line == "QUIT") "BYE" else try {
                val parts = fields(line)
                require(parts.size == 3 && parts[0] == "POINT")
                position(polygon, Point(coordinate(parts[1]), coordinate(parts[2])))
            } catch (_: IllegalArgumentException) { "ERR" }
            output.write(reply + "\n"); output.flush()
            if (reply == "BYE") break
        }
    }
}

fun main(args: Array<String>) {
    try {
        when {
            args.size == 3 && args[0] == "server" -> {
                val polygon = loadPolygon(args[2])
                ServerSocket(port(args[1])).use { server ->
                    while (true) {
                        val socket = server.accept()
                        thread { try { serve(socket, polygon) } catch (_: java.io.IOException) { socket.close() } }
                    }
                }
            }
            args.size == 3 && args[0] == "client" -> Socket(args[1], port(args[2])).use { s ->
                val input = s.getInputStream().bufferedReader(Charsets.UTF_8)
                val output = s.getOutputStream().bufferedWriter(Charsets.UTF_8)
                while (true) {
                    val line = readLine() ?: break
                    output.write(line + "\n"); output.flush()
                    val reply = input.readLine() ?: break
                    println(reply)
                    if (reply == "BYE") break
                }
            }
            else -> error("Usage: java -jar polygon.jar server PORT polygon.txt | client HOST PORT")
        }
    } catch (e: Exception) {
        System.err.println("Error: ${e.message}")
        kotlin.system.exitProcess(1)
    }
}
