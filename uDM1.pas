unit uDM1;

interface

uses
  System.SysUtils, System.Classes, Data.DB, DBAccess, Uni, UniProvider, PostgreSQLUniProvider, MemDS;

type
  TDM1 = class(TDataModule)
    UniConnection1: TUniConnection;
    PostgreSQLUniProvider1: TPostgreSQLUniProvider;
    UniQuery1: TUniQuery;
    procedure DataModuleCreate(Sender: TObject);
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  DM1: TDM1;

implementation

{%CLASSGROUP 'System.Classes.TPersistent'}

{$R *.dfm}


procedure TDM1.DataModuleCreate(Sender: TObject);
begin
  UniConnection1.ConnectString :=
    'Provider Name=PostgreSQL;Data Source=localhost;Database=wfDB1;User ID=wfcch;Password=24922000wfcch;Login Prompt=False';
end;

end.
