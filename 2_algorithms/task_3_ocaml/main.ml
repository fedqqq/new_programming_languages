let invalid () = failwith "INVALID"

let main () =
  let read_row count =
    let line = try read_line () with End_of_file -> invalid () in
    let parts = String.split_on_char ' ' (String.map (fun c -> if c = '\t' || c = '\r' then ' ' else c) line)
      |> List.filter (fun s -> s <> "") in
    if List.length parts <> count then invalid ();
    Array.of_list (List.map int_of_string parts)
  in
  let header = read_row 1 in
  let n = header.(0) in
  if n < 1 || n > 1000 then invalid ();
  let preferences () = Array.init n (fun _ ->
    let row = read_row n in
    let seen = Array.make n false in
    Array.iteri (fun i x ->
      if x < 1 || x > n || seen.(x-1) then invalid ();
      seen.(x-1) <- true; row.(i) <- x-1) row;
    row)
  in
  let students = preferences () in
  let mentors = preferences () in
  (try while true do if String.trim (read_line ()) <> "" then invalid () done with End_of_file -> ());
  let rank = Array.init n (fun m ->
    let result = Array.make n 0 in
    Array.iteri (fun r s -> result.(s) <- r) mentors.(m); result) in
  let assigned = Array.make n (-1) and occupant = Array.make n (-1) in
  let next = Array.make n 0 and free = Queue.create () in
  for s = 0 to n-1 do Queue.add s free done;
  while not (Queue.is_empty free) do
    let s = Queue.take free in
    let m = students.(s).(next.(s)) in
    next.(s) <- next.(s) + 1;
    let old = occupant.(m) in
    if old = -1 || rank.(m).(s) < rank.(m).(old) then begin
      occupant.(m) <- s; assigned.(s) <- m;
      if old <> -1 then begin assigned.(old) <- -1; Queue.add old free end
    end else Queue.add s free
  done;
  for s = 0 to n-1 do
    let i = ref 0 in
    while students.(s).(!i) <> assigned.(s) do
      let m = students.(s).(!i) in
      if rank.(m).(s) < rank.(m).(occupant.(m)) then failwith "UNSTABLE";
      incr i
    done
  done;
  Array.iteri (fun s m -> Printf.printf "%d %d\n" (s+1) (m+1)) assigned;
  print_endline "STABLE"

let () = try main () with _ -> prerr_endline "INVALID or verification failed"; exit 1
