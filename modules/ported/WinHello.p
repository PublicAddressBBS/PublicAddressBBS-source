unit PAWinHello;

interface
uses ClassicSDK, BBSHeaders;

procedure MAIN(AllGlobals: AllGlobalsPtr);

implementation

procedure MAIN(AllGlobals: AllGlobalsPtr);
begin
    with AllGlobals^ do
        if (CompatRef = CompatReference) and (Message = XUserActive) then
        begin
            SendANSIString('Hello from WinHello.', true, Procs);
            DoCR(1, Procs);
            PopModule(Procs);
        end;
end;

end.
