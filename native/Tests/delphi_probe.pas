{ SPDX-License-Identifier: GPL-3.0-or-later }
{ Adapter for the two unmodified PhyxCalc 2.5.3 units in a separate directory.
  Compile in Delphi mode with Windows-1252 source encoding. }
program delphi_probe;
uses SysUtils, EarleyParser, CalcUnit;
var
  expression: TExpression;
  line: ansistring;
  original: TInterpreter;
  n: extended;
begin
  original := TInterpreter.Create(18);
  while not EOF(input) do begin
    readln(line);
    try
      expression := original.get(line);
      if expression = nil then writeln('OK')
      else begin
        try
          n := expression.evaluate;
          writeln('VALUE', #9, FloatToStrF(n, ffGeneral, 17, 0), #9,
                  expression.unitstring, #9, expression.multiline);
        finally
          expression.Free;
        end;
      end;
    except
      on e: exception do writeln('ERROR', #9, e.Message);
    end;
  end;
end.
