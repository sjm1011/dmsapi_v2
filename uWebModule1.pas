unit uWebModule1;

interface

uses
  System.SysUtils, System.Classes, Web.HTTPApp;

type
  TWebModule1 = class(TWebModule)
    procedure WebModule1DefaultHandlerAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
    procedure WebModule1act_loginAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
    procedure WebModule1act_TestAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  WebModuleClass: TComponentClass = TWebModule1;

implementation

uses
  uCommon,
  uAppConfig,
  System.JSON,
  Data.DB,
  DBAccess,
  Uni,
  UniProvider,
  PostgreSQLUniProvider,
  JOSE.Core.JWT,
  JOSE.Core.Builder,
  System.Generics.Collections,
  System.SyncObjs;

var
  GlobalJWTSecret: string;
  UserPwdMap: TDictionary<string, string>;
  UserPwdLock: TCriticalSection;

{%CLASSGROUP 'System.Classes.TPersistent'}

{$R *.dfm}


function CreateUniConnection: TUniConnection;
var
  DBConfig: TDBConfig;
begin
  DBConfig := LoadDBConfig(AppIniFileName);

  Result := TUniConnection.Create(nil);
  with Result do
  begin
    ProviderName := DBConfig.ProviderName;
    Server := DBConfig.Server;
    Port := DBConfig.Port;
    Database := DBConfig.Database;
    Username := DBConfig.Username;
    Password := DBConfig.Password;
    Pooling := DBConfig.Pooling;
    PoolingOptions.MinPoolSize := DBConfig.MinPoolSize;
    PoolingOptions.MaxPoolSize := DBConfig.MaxPoolSize;
  end;

end;

function CreateUniQuery(UniConnection: TUniConnection; ReadOnly: Boolean): TUniQuery;
begin
  Result := TUniQuery.Create(nil);
  Result.Connection := UniConnection;
  Result.ReadOnly := ReadOnly;
end;

procedure TWebModule1.WebModule1act_loginAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
var
  Conn: TUniConnection;
  qryUSER: TUniQuery;
  RequestObj, RootObj, DataObj: TJSONObject;
  Uid, Pwd, JSONStr: string;
  LToken: TJWT;
  LCompactToken: string;
begin
  DataObj := TJSONObject.Create;
  RootObj := TJSONObject.Create;
  try
    RequestObj := TJSONObject.ParseJSONValue(Request.Content) as TJSONObject;
    if Assigned(RequestObj) then
    begin
      try
        if RequestObj.TryGetValue<string>('uid', Uid) and
          RequestObj.TryGetValue<string>('pwd', Pwd) then
        begin
          Conn := CreateUniConnection;
          qryUSER := CreateUniQuery(Conn, True);
          try
            with qryUSER do
            begin
              Close;
              SQL.Clear;
              SQL.Add('select * from wf_users');
              SQL.Add(' where usr_uid = :usr_uid');
              SQL.Add('   and usr_pwd = :usr_pwd');
              SQL.Add('   and usr_dc  = :usr_dc');
              ParamByName('usr_uid').Value := Uid;
              ParamByName('usr_pwd').Value := StringToMD5(Pwd);
              ParamByName('usr_dc').Value := 'N';
              Open;
            end;
            if qryUSER.RecordCount = 0 then
            begin
              with RootObj do
              begin
                AddPair('success', TJSONBool.Create(False));
                AddPair('data', DataObj);
                AddPair('error', '使用者帳戶或密碼錯誤。');
              end;
            end
            else
            begin
              LToken := TJWT.Create;
              try
                LToken.Claims.Issuer := 'dmsapi';
                LToken.Claims.Subject := Uid;
                LToken.Claims.Expiration := Now + 1; // Expires in 1 day
                LToken.Claims.SetClaimOfType<string>('name', qryUSER.FieldByName('usr_name').AsString);
                LToken.Claims.SetClaimOfType<string>('role', qryUSER.FieldByName('usr_role').AsString);

                LCompactToken := TJOSE.SHA256CompactToken(GlobalJWTSecret, LToken);
              finally
                LToken.Free;
              end;

              UserPwdLock.Enter;
              try
                UserPwdMap.AddOrSetValue(Uid, EncryptString(Pwd)); // 將密碼加密後存入全域字典中，以便後續呼叫其他系統
              finally
                UserPwdLock.Leave;
              end;

              with DataObj do
              begin
                AddPair('id', Uid);
                AddPair('name', qryUSER.FieldByName('usr_name').AsString);
                AddPair('role', qryUSER.FieldByName('usr_role').AsString);
                AddPair('group', qryUSER.FieldByName('usr_group').AsString);
                AddPair('token', LCompactToken);
              end;
              with RootObj do
              begin
                AddPair('success', TJSONBool.Create(True));
                AddPair('data', DataObj);
                AddPair('error', '');
              end;
            end;
          finally
            qryUSER.Free;
            Conn.Free;
          end;
        end
        else
        begin
          with RootObj do
          begin
            AddPair('success', TJSONBool.Create(False));
            AddPair('data', DataObj);
            AddPair('error', 'JSON 解析失敗，格式不正確。');
          end;
        end;
      finally
        RequestObj.Free;
      end;
    end
    else
    begin
      with RootObj do
      begin
        AddPair('success', TJSONBool.Create(False));
        AddPair('data', DataObj);
        AddPair('error', 'JSON 解析失敗，格式不正確。');
      end;
    end;
    JSONStr := RootObj.Format;
    Response.Content := JSONStr;
    Response.ContentType := 'application/json';
  finally
    RootObj.Free;
  end;
end;

procedure TWebModule1.WebModule1act_TestAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
var
  RootObj, DataObj: TJSONObject;
  JSONStr, AuthHeader, TokenStr: string;
  LToken: TJWT;
  NameStr, RoleStr, EpwdStr: string;
  CacheCount: Integer;
begin
  RootObj := TJSONObject.Create;
  DataObj := TJSONObject.Create;
  try
    AuthHeader := Request.Authorization;
    if AuthHeader.StartsWith('Bearer ', True) then
      TokenStr := Copy(AuthHeader, 8, Length(AuthHeader))
    else
      TokenStr := AuthHeader;

    if TokenStr = '' then
    begin
      with RootObj do
      begin
        AddPair('success', TJSONBool.Create(False));
        AddPair('data', DataObj);
        AddPair('error', '未提供 Token 或格式不正確。');
      end;
    end
    else
    begin
      try
        LToken := TJOSE.Verify(GlobalJWTSecret, TokenStr);
        if Assigned(LToken) then
        begin
          try
            if LToken.Verified then
            begin
              if (LToken.Claims.HasExpiration) and (LToken.Claims.Expiration < Now) then
              begin
                with RootObj do
                begin
                  AddPair('success', TJSONBool.Create(False));
                  AddPair('data', DataObj);
                  AddPair('error', 'Token 已過期。');
                end;
              end
              else
              begin
                LToken.Claims.JSON.TryGetValue<string>('name', NameStr);
                LToken.Claims.JSON.TryGetValue<string>('role', RoleStr);

                UserPwdLock.Enter;
                try
                  if not UserPwdMap.TryGetValue(LToken.Claims.Subject, EpwdStr) then
                    EpwdStr := '';
                  CacheCount := UserPwdMap.Count;
                finally
                  UserPwdLock.Leave;
                end;

                with DataObj do
                begin
                  AddPair('id', LToken.Claims.Subject);
                  if NameStr <> '' then
                    AddPair('name', NameStr);
                  if RoleStr <> '' then
                    AddPair('role', RoleStr);
                  if EpwdStr <> '' then
                    AddPair('epwd', DecryptString(EpwdStr));

                  if LToken.Claims.HasExpiration then
                    AddPair('exp', FormatDateTime('yyyy-mm-dd hh:nn:ss', LToken.Claims.Expiration));

                  AddPair('pwd_cache_count', TJSONNumber.Create(CacheCount));
                end;

                with RootObj do
                begin
                  AddPair('success', TJSONBool.Create(True));
                  AddPair('data', DataObj);
                  AddPair('error', '');
                end;
              end;
            end
            else
            begin
              with RootObj do
              begin
                AddPair('success', TJSONBool.Create(False));
                AddPair('data', DataObj);
                AddPair('error', 'Token 驗證失敗 (簽章無效)。');
              end;
            end;
          finally
            LToken.Free;
          end;
        end
        else
        begin
          with RootObj do
          begin
            AddPair('success', TJSONBool.Create(False));
            AddPair('data', DataObj);
            AddPair('error', '無效的 Token 格式。');
          end;
        end;
      except
        on E: Exception do
        begin
          with RootObj do
          begin
            AddPair('success', TJSONBool.Create(False));
            AddPair('data', DataObj);
            AddPair('error', 'Token 驗證發生錯誤：' + E.Message);
          end;
        end;
      end;
    end;

    JSONStr := RootObj.Format;
    Response.Content := JSONStr;
    Response.ContentType := 'application/json';
  finally
    RootObj.Free;
  end;
end;

procedure TWebModule1.WebModule1DefaultHandlerAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
var
  DBConfig: TDBConfig;
begin
  DBConfig := LoadDBConfig(AppIniFileName);

  Response.Content :=
    '<html>' +
    '<style> body {font-family: Consolas, "Courier New", monospace;} </style>' +
    '<head><title>dmsapi</title></head>' +
    '<body><B>dmsapi</B>' +
    '<BR>AppPath:' + AppPath +
    '<BR>AppFileName:' + AppFileName +
    '<BR>AppIniFileName:' + AppIniFileName +
    '<BR>ProviderName:' + DBConfig.ProviderName +
    '<BR>Server:' + DBConfig.Server +
    '<BR>Database:' + DBConfig.Database +
    '<BR>UserID:' + DBConfig.Username +
    '<BR>Password:' + StringOfChar('*', Length(DBConfig.Password)) +
    '<BR>Pooling:' + DBConfig.Pooling.ToString(TUseBoolStrs.True) +
    '<BR>MinPoolSize:' + DBConfig.MinPoolSize.ToString +
    '<BR>MaxPoolSize:' + DBConfig.MaxPoolSize.ToString +
    '</body></html>';

  Handled := True;
end;

initialization

GlobalJWTSecret := TGUID.NewGuid.ToString() + TGUID.NewGuid.ToString();
UserPwdMap := TDictionary<string, string>.Create;
UserPwdLock := TCriticalSection.Create;

finalization

UserPwdMap.Free;
UserPwdLock.Free;

end.
