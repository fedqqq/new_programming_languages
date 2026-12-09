with Ada.Text_IO; use Ada.Text_IO;
with Ada.Integer_Text_IO; use Ada.Integer_Text_IO;
with Ada.Command_Line;

procedure Main is
   type Values is array (Positive range <>) of Integer;
   type Summary is record
      Length, Prefix, Suffix, Best_Length, Best_Start : Natural := 0;
      Left_Value, Right_Value, Best_Value : Integer := 0;
   end record;
   N, K : Integer;

   function Scan (A : Values; L, R : Positive) return Summary is
      S : Summary;
      Run_Start : Positive := L;
      Run_Length : Natural;
   begin
      S.Length := R - L + 1;
      S.Left_Value := A (L);
      S.Right_Value := A (R);
      S.Best_Start := L;
      S.Best_Value := A (L);
      for I in L .. R loop
         if I > L and then A (I) /= A (I - 1) then
            Run_Start := I;
         end if;
         Run_Length := I - Run_Start + 1;
         if Run_Start = L then S.Prefix := Run_Length; end if;
         if Run_Length > S.Best_Length then
            S.Best_Length := Run_Length;
            S.Best_Start := Run_Start;
            S.Best_Value := A (I);
         end if;
      end loop;
      S.Suffix := R - Run_Start + 1;
      return S;
   end Scan;

   function Merge (L, R : Summary; Right_Start : Positive) return Summary is
      S : Summary := L;
      Cross_Length, Cross_Start : Natural;
      procedure Consider (Len, Start : Natural; Value : Integer) is
      begin
         if Len > S.Best_Length or else
           (Len = S.Best_Length and then Start < S.Best_Start)
         then
            S.Best_Length := Len;
            S.Best_Start := Start;
            S.Best_Value := Value;
         end if;
      end Consider;
   begin
      S.Length := L.Length + R.Length;
      S.Right_Value := R.Right_Value;
      S.Suffix := R.Suffix;
      Consider (R.Best_Length, R.Best_Start, R.Best_Value);
      if L.Right_Value = R.Left_Value then
         Cross_Length := L.Suffix + R.Prefix;
         Cross_Start := Right_Start - L.Suffix;
         Consider (Cross_Length, Cross_Start, L.Right_Value);
         if L.Prefix = L.Length then S.Prefix := L.Length + R.Prefix; end if;
         if R.Suffix = R.Length then S.Suffix := R.Length + L.Suffix; end if;
      end if;
      return S;
   end Merge;
begin
   Get (N); Get (K);
   if N not in 1 .. 1_000_000 or else K < 1 or else K > N or else K > 32 then
      raise Constraint_Error;
   end if;
   declare
      A : Values (1 .. N);
      Results : array (1 .. K) of Summary;
      Starts : array (1 .. K) of Positive;
      Combined, Sequential : Summary;
      Offset : Positive := 1;
      Size : Positive;
   begin
      for I in A'Range loop
         Get (A (I));
         if A (I) not in -1_000_000_000 .. 1_000_000_000 then raise Constraint_Error; end if;
      end loop;
      declare
         Extra : Character;
      begin
         while not End_Of_File loop
            if End_Of_Line then
               Skip_Line;
            else
               Get (Extra);
               if Extra /= ' ' and then Extra /= ASCII.HT and then Extra /= ASCII.CR then
                  raise Constraint_Error;
               end if;
            end if;
         end loop;
      end;
      declare
         task type Worker (Id, First, Last : Positive);
         task body Worker is
         begin
            Results (Id) := Scan (A, First, Last);
         end Worker;
         type Worker_Access is access Worker;
         Workers : array (1 .. K) of Worker_Access;
      begin
         for I in 1 .. K loop
            Size := N / K;
            if I <= N mod K then Size := Size + 1; end if;
            Starts (I) := Offset;
            Workers (I) := new Worker (I, Offset, Offset + Size - 1);
            Offset := Offset + Size;
         end loop;
      end; -- All workers terminate before summaries are merged.
      Combined := Results (1);
      for I in 2 .. K loop Combined := Merge (Combined, Results (I), Starts (I)); end loop;
      Sequential := Scan (A, 1, N);
      if Combined.Best_Length /= Sequential.Best_Length or else
        Combined.Best_Start /= Sequential.Best_Start or else
        Combined.Best_Value /= Sequential.Best_Value
      then raise Program_Error; end if;
      Put (Combined.Best_Length, Width => 0); Put (' ');
      Put (Combined.Best_Start, Width => 0); Put (' ');
      Put (Combined.Best_Start + Combined.Best_Length - 1, Width => 0); Put (' ');
      Put (Combined.Best_Value, Width => 0); New_Line;
   end;
exception
   when others =>
      Put_Line (Standard_Error, "INVALID or verification failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Main;
