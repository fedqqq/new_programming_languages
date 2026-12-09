#!/usr/bin/env escript
%%! -noshell

main(Args) ->
    try run(Args)
    catch _:Reason -> io:format(standard_error, "Error: ~p~n", [Reason]), halt(1)
    end.

port(Text) ->
    P = list_to_integer(Text),
    true = P >= 1 andalso P =< 65535,
    P.

run(["server", Port, Path]) ->
    {ok, Data} = file:read_file(Path),
    Lines = binary:split(Data, <<"\n">>, [global]),
    Ref0 = case Lines of [Only] -> Only; [Only, <<>>] -> Only end,
    Ref = strip_cr(Ref0),
    true = valid_bits(Ref) andalso byte_size(Ref) =< 4096,
    {ok, Listener} = gen_tcp:listen(port(Port), [binary, {packet,line}, {active,false},
                                              {reuseaddr,true}, {packet_size,16384}]),
    accept(Listener, Ref);
run(["client", Host, Port]) ->
    {ok, Socket} = gen_tcp:connect(Host, port(Port), [binary, {packet,line}, {active,false}]),
    try client(Socket) after gen_tcp:close(Socket) end;
run(_) -> error("Usage: escript main.escript server PORT reference | client HOST PORT").

strip_cr(Bin) ->
    case byte_size(Bin) of
        0 -> Bin;
        N -> case binary:at(Bin, N-1) of 13 -> binary:part(Bin,0,N-1); _ -> Bin end
    end.

valid_bits(Bin) -> byte_size(Bin) > 0 andalso bits(Bin).
bits(<<>>) -> true;
bits(<<B,Rest/binary>>) when B =:= $0; B =:= $1 -> bits(Rest);
bits(_) -> false.

accept(Listener, Ref) ->
    {ok, Socket} = gen_tcp:accept(Listener),
    Pid = spawn(fun() -> receive {start, S} ->
        try serve(S, Ref) after gen_tcp:close(S) end
    end end),
    ok = gen_tcp:controlling_process(Socket, Pid),
    Pid ! {start, Socket},
    accept(Listener, Ref).

serve(Socket, Ref) ->
    case gen_tcp:recv(Socket, 0) of
        {ok, Line} ->
            Command = strip_cr(binary:part(Line,0,byte_size(Line)-1)),
            case Command of
                <<"QUIT">> -> gen_tcp:send(Socket, <<"BYE\n">>);
                _ ->
                    Reply = reply(Command, Ref),
                    case gen_tcp:send(Socket, [Reply, <<"\n">>]) of
                        ok -> serve(Socket, Ref);
                        _ -> ok
                    end
            end;
        _ -> ok
    end.

reply(<<"ALIGN ", Input/binary>>, Ref) ->
    case byte_size(Input) =:= byte_size(Ref) andalso valid_bits(Input) of
        true -> shift(Input, Ref, 0, byte_size(Ref));
        false -> <<"ERR">>
    end;
reply(_, _) -> <<"ERR">>.

shift(_, _, N, N) -> <<"NO MATCH">>;
shift(Input, Ref, S, N) ->
    case equal_at(Input, Ref, S, 0, N) of
        true -> [<<"SHIFT ">>, integer_to_binary(S)];
        false -> shift(Input, Ref, S+1, N)
    end.
equal_at(_, _, _, N, N) -> true;
equal_at(Input, Ref, S, I, N) ->
    binary:at(Input, (I+S) rem N) =:= binary:at(Ref,I)
        andalso equal_at(Input,Ref,S,I+1,N).

client(Socket) ->
    case io:get_line("") of
        eof -> ok;
        Line ->
            Data = case lists:reverse(Line) of [$\n|_] -> Line; _ -> Line ++ "\n" end,
            ok = gen_tcp:send(Socket, Data),
            case gen_tcp:recv(Socket,0) of
                {ok, Reply} -> io:put_chars(Reply),
                    case Reply of <<"BYE\n">> -> ok; _ -> client(Socket) end;
                _ -> ok
            end
    end.
