unit uAppConfig;

interface

uses
  System.SysUtils, System.JSON, System.IOUtils, System.NetEncoding, Winapi.Windows;

type
  // 定義連線參數結構
  TDBConfig = record
    ProviderName: string;
    Server: string;
    Port: Integer;
    Database: string;
    Username: string;
    Password: string;
    Pooling: Boolean;
    MinPoolSize: Integer;
    MaxPoolSize: Integer;
  end;

procedure SaveDBConfig(const IniFileName: string; const ADBConfig: TDBConfig);
function LoadDBConfig(const IniFileName: string): TDBConfig;

// 內部私有函式：DPAPI 加密 + Base64 (不換行)
function EncryptString(const AText: string): string;
// 內部私有函式：Base64 還原 + DPAPI 解密
function DecryptString(const ABase64Text: string): string;

implementation

// -----------------------------------------------------------------------------
// Windows DPAPI 底層宣告
// -----------------------------------------------------------------------------
type
  DATA_BLOB = record
    cbData: DWORD;
    pbData: PByte;
  end;

  PDATA_BLOB = ^DATA_BLOB;

const
  CRYPTPROTECT_UI_FORBIDDEN = $00000001;
  CRYPTPROTECT_LOCAL_MACHINE = $00000004;

function CryptProtectData(
  pDataIn: PDATA_BLOB;
  szDataDescr: PWideChar;
  pOptionalEntropy: PDATA_BLOB;
  pvReserved: Pointer;
  pPromptStruct: Pointer;
  dwFlags: DWORD;
  pDataOut: PDATA_BLOB): BOOL; stdcall; external 'crypt32.dll';

function CryptUnprotectData(
  pDataIn: PDATA_BLOB;
  ppszDataDescr: Pointer;
  pOptionalEntropy: PDATA_BLOB;
  pvReserved: Pointer;
  pPromptStruct: Pointer;
  dwFlags: DWORD;
  pDataOut: PDATA_BLOB): BOOL; stdcall; external 'crypt32.dll';

// 內部私有函式：DPAPI 加密 + Base64 (不換行)
function EncryptString(const AText: string): string;
var
  DataIn, DataOut: DATA_BLOB;
  InBytes, OutBytes: TBytes;
  Base64Encoder: TBase64Encoding;
begin
  Result := '';
  if AText = '' then
    Exit;

  InBytes := TEncoding.UTF8.GetBytes(AText);
  DataIn.cbData := Length(InBytes);
  DataIn.pbData := @InBytes[0];

  if CryptProtectData(@DataIn, nil, nil, nil, nil,
    CRYPTPROTECT_UI_FORBIDDEN or CRYPTPROTECT_LOCAL_MACHINE,
    @DataOut) then
  begin
    try
      SetLength(OutBytes, DataOut.cbData);
      Move(DataOut.pbData^, OutBytes[0], DataOut.cbData);

      // 確保一條龍不換行，乾淨存入 JSON
      Base64Encoder := TBase64Encoding.Create(0);
      try
        Result := Base64Encoder.EncodeBytesToString(OutBytes);
      finally
        Base64Encoder.Free;
      end;
    finally
      LocalFree(HLOCAL(DataOut.pbData));
    end;
  end;
end;

// 內部私有函式：Base64 還原 + DPAPI 解密
function DecryptString(const ABase64Text: string): string;
var
  DataIn, DataOut: DATA_BLOB;
  InBytes, OutBytes: TBytes;
begin
  Result := '';
  if ABase64Text = '' then
    Exit;

  InBytes := TNetEncoding.Base64.DecodeStringToBytes(ABase64Text);
  DataIn.cbData := Length(InBytes);
  DataIn.pbData := @InBytes[0];

  if CryptUnprotectData(@DataIn, nil, nil, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, @DataOut) then
  begin
    try
      SetLength(OutBytes, DataOut.cbData);
      Move(DataOut.pbData^, OutBytes[0], DataOut.cbData);
      Result := TEncoding.UTF8.GetString(OutBytes);
    finally
      LocalFree(HLOCAL(DataOut.pbData));
    end;
  end;
end;

procedure SaveDBConfig(const IniFileName: string; const ADBConfig: TDBConfig);
var
  JsonObj: TJSONObject;
  EncryptedPwd: string;
begin
  JsonObj := TJSONObject.Create;
  try
    // 建立 JSON 結構
    JsonObj.AddPair('ProviderName', EncryptString(ADBConfig.ProviderName));
    JsonObj.AddPair('Server', EncryptString(ADBConfig.Server));
    JsonObj.AddPair('Port', EncryptString(ADBConfig.Port.ToString));
    JsonObj.AddPair('Database', EncryptString(ADBConfig.Database));
    JsonObj.AddPair('UserID', EncryptString(ADBConfig.Username));
    JsonObj.AddPair('Password', EncryptString(ADBConfig.Password));
    JsonObj.AddPair('Pooling', TJSONBool.Create(ADBConfig.Pooling));
    JsonObj.AddPair('MinPoolSize', TJSONNumber.Create(ADBConfig.MinPoolSize));
    JsonObj.AddPair('MaxPoolSize', TJSONNumber.Create(ADBConfig.MaxPoolSize));
    // 將 JSON 轉為文字並寫入檔案 (使用 TFile 處理開檔關檔)
    // JsonObj.ToString 預設不會有換行，若要美化排版可用 JsonObj.Format()
    TFile.WriteAllText(IniFileName, JsonObj.Format, TEncoding.UTF8);
  finally
    JsonObj.Free;
  end;
end;

function LoadDBConfig(const IniFileName: string): TDBConfig;
var
  JsonStr: string;
  JsonVal: TJSONValue;
  JsonObj: TJSONObject;
begin
  FillChar(Result, SizeOf(Result), 0);

  if not TFile.Exists(IniFileName) then
  begin
    Result.ProviderName := 'PostgreSQL';
    Result.Server := 'localhost';
    Result.Port := 5432;
    Result.Database := 'WFDB1';
    Result.Username := 'wfcch';
    Result.Password := '24922000wfcch';
    Result.Pooling := True;
    Result.MinPoolSize := 0;
    Result.MaxPoolSize := 100;
    SaveDBConfig(IniFileName, Result);
  end
  else
  begin
    JsonStr := TFile.ReadAllText(IniFileName, TEncoding.UTF8);
    JsonVal := TJSONObject.ParseJSONValue(JsonStr);
    if JsonVal is TJSONObject then
    begin
      JsonObj := TJSONObject(JsonVal);
      try
        Result.ProviderName := DecryptString(JsonObj.GetValue<string>('ProviderName'));
        Result.Server := DecryptString(JsonObj.GetValue<string>('Server'));
        Result.Port := DecryptString(JsonObj.GetValue<string>('Port')).ToInteger;
        Result.Database := DecryptString(JsonObj.GetValue<string>('Database'));
        Result.Username := DecryptString(JsonObj.GetValue<string>('UserID'));
        Result.Password := DecryptString(JsonObj.GetValue<string>('Password'));
        Result.Pooling := JsonObj.GetValue<Boolean>('Pooling');
        Result.MinPoolSize := JsonObj.GetValue<Integer>('MinPoolSize');
        Result.MaxPoolSize := JsonObj.GetValue<Integer>('MaxPoolSize');
      finally
        JsonObj.Free;
      end;
    end;
  end;
end;

end.
