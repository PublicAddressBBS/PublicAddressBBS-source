{Production KEYS contains four paths and 516-byte command records.}
type
 HierCommand=packed record
  trigger:Integer;displayText,keyword:Str255;pushCaller,pad:Byte;
 end;
 HierCommandPtr=^HierCommand;
var
 savedHost:PDHostPtr;keys:Handle;keyCount:Integer;
 prefVisible,system7:Boolean;savedModuleID:Integer;
 prefDialog:DialogPtr;itemList:ListHandle;
 lastRow,editRow:Integer;lastClick:LongInt;addingRow:Boolean;
