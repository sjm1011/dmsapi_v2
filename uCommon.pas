unit uCommon;

interface


function AppPath: string;
function AppFileName: string;
function AppIniFileName: string;

function StringToMD5(const AStr: string): string;

implementation

uses
  System.SysUtils,
  System.IniFiles,
  System.IOUtils,
  System.NetEncoding,
  System.Hash,
  Winapi.Windows;

function AppPath: string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(AppFileName));
end;

function AppFileName: string;
begin
  Result := GetModuleName(HInstance);
end;

function AppIniFileName: string;
begin
  Result := ChangeFileExt(AppFileName, '.ini');
end;

function StringToMD5(const AStr: string): string;
begin
  Result := UpperCase(THashMD5.GetHashString(AStr));
end;

end.
