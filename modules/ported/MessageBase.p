unit PAMessageBase;
{PA filename: Message Base}
{PA keyword: MSGBASE}
{PA host: v1.0b4d6}
{PA code name: Messages}
interface
uses ClassicSDK,BBSHeaders;
procedure Main(globals:Ptr);
implementation
{$I MessageBaseCore.inc}
end.
