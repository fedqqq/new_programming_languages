import core.thread : Thread;
import core.sync.mutex : Mutex;
import std.stdio;
import std.string : split;
import std.conv : to;
import std.exception : enforce;

// Only these shared structures are accessed by workers. The map is always locked.
__gshared long[] tickets;
__gshared bool[] accepted;
__gshared bool[long] used;
__gshared Mutex gate;

void main() {
    try {
        string[] tokens;
        foreach (line; stdin.byLine()) tokens ~= line.idup.split();
        enforce(tokens.length >= 2, "INVALID");
        auto n = tokens[0].to!int;
        auto k = tokens[1].to!int;
        enforce(n >= 1 && n <= 100000 && k >= 1 && k <= n && k <= 32, "INVALID");
        enforce(tokens.length == n + 2, "INVALID");
        tickets.length = n;
        accepted.length = n;
        foreach (i; 0 .. n) {
            tickets[i] = tokens[i+2].to!long;
            enforce(tickets[i] >= 1 && tickets[i] <= 1000000000, "INVALID");
        }
        gate = new Mutex;
        Thread[] workers;
        Thread makeWorker(int r) {
            return new Thread({
                for (int i = r; i < n; i += k) {
                    synchronized (gate) {
                        if ((tickets[i] in used) is null) {
                            used[tickets[i]] = true;
                            accepted[i] = true;
                        }
                    }
                }
            });
        }
        foreach (r; 0 .. k) workers ~= makeWorker(r);
        foreach (worker; workers) worker.start();
        foreach (worker; workers) worker.join();
        size_t count;
        foreach (i; 0 .. n) {
            if (accepted[i]) ++count;
            writeln(i+1, " ", tickets[i], " ", accepted[i] ? "ACCEPTED" : "ALREADY_USED");
        }
        enforce(count == used.length, "Consistency check failed");
        writeln(count, " ACCEPTED");
        writeln(n-count, " ALREADY_USED");
    } catch (Exception e) {
        stderr.writeln(e.msg);
        import core.stdc.stdlib : exit;
        exit(1);
    }
}
