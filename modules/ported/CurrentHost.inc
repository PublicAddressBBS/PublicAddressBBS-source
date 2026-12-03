{Minimal Public Address v1.0b4d6 host interface for new modules.
 Use with ClassicSDK and BBSHeaders. BBSHeaders supplies compatible callbacks;
 its historical AllGlobals/UserInfo/Terminal records are not current host views.

 Verified against ProdDisplayTypes.inc and original v1.0b4d6 UseModem XTRN:
 $0408 tests the long signature, $0412 reads event at 152, and $0468 passes
 the callback table at 274. These are byte offsets in the host-owned record.
 Gaps are packed bytes: do not replace them with unpacked Byte arrays.

 This intentionally small view does not invent current layouts for other fields.
 Import a documented module-specific ABI include when more host state is needed.}
const
    CurrentHostSignature = $0100B002;
type
    CurrentHostPtr = ^CurrentHost;
    CurrentHost = record
        Signature: LongInt;
        reserved4: packed array[4..151] of Byte;
        Message: Integer;
        reserved154: packed array[154..273] of Byte;
        Procs: ProcArray;
    end;
