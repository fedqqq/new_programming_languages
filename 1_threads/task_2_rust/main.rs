use std::{collections::HashSet, io::{self, Read}, thread};

fn successes(start: u32, end: u32, graph: &[Vec<(usize, usize)>], source: usize, target: usize) -> u32 {
    let mut count = 0;
    let mut stack = Vec::with_capacity(graph.len());
    for mask in start..end {
        stack.clear();
        stack.push(source);
        let mut visited = 1u32 << source;
        while let Some(v) = stack.pop() {
            if v == target { count += 1; break; }
            for &(next, edge) in &graph[v] {
                if mask & (1 << edge) != 0 && visited & (1 << next) == 0 {
                    visited |= 1 << next;
                    stack.push(next);
                }
            }
        }
    }
    count
}

fn run() -> Result<(), String> {
    let mut input = String::new();
    io::stdin().read_to_string(&mut input).map_err(|e| e.to_string())?;
    let values: Vec<usize> = input.split_whitespace().map(|s| s.parse().map_err(|_| "INVALID".to_string())).collect::<Result<_, _>>()?;
    if values.len() < 5 { return Err("INVALID".into()); }
    let (n, m, k, source, target) = (values[0], values[1], values[2], values[3], values[4]);
    if !(2..=20).contains(&n) || m > 20 || k == 0 || k > 32 || k > (1 << m)
        || source == 0 || source > n || target == 0 || target > n || source == target || values.len() != 5 + 2 * m {
        return Err("INVALID".into());
    }
    let mut graph = vec![vec![]; n];
    let mut edges = HashSet::new();
    for i in 0..m {
        let (a, b) = (values[5 + 2*i], values[6 + 2*i]);
        if a == 0 || b == 0 || a > n || b > n || a == b || !edges.insert((a.min(b), a.max(b))) { return Err("INVALID".into()); }
        graph[a-1].push((b-1, i));
        graph[b-1].push((a-1, i));
    }
    let total = 1u32 << m;
    let parallel: u32 = thread::scope(|scope| {
        let mut workers = Vec::new();
        for r in 0..k {
            let graph = &graph;
            let start = total * r as u32 / k as u32;
            let end = total * (r + 1) as u32 / k as u32;
            workers.push(scope.spawn(move || successes(start, end, graph, source-1, target-1)));
        }
        workers.into_iter().map(|w| w.join().expect("worker failed")).sum()
    });
    if parallel != successes(0, total, &graph, source-1, target-1) { return Err("Sequential check failed".into()); }
    println!("{} {}", parallel, total);
    Ok(())
}

fn main() {
    if let Err(e) = run() { eprintln!("{}", e); std::process::exit(1); }
}
