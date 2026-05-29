library dmsapi;

uses
  Winapi.ActiveX,
  System.Win.ComObj,
  Web.WebBroker,
  Web.Win.ISAPIApp,
  Web.Win.ISAPIThreadPool,
  uWebModule1 in 'uWebModule1.pas' {WebModule1: TWebModule},
  uDM1 in 'uDM1.pas' {DM1: TDataModule},
  uCommon in 'uCommon.pas',
  uAppConfig in 'uAppConfig.pas';

{$R *.res}

exports
  GetExtensionVersion,
  HttpExtensionProc,
  TerminateExtension;

begin
  CoInitFlags := COINIT_MULTITHREADED;
  Application.Initialize;
  Application.WebModuleClass := WebModuleClass;
  Application.CreateForm(TDM1, DM1);
  Application.Run;
end.
