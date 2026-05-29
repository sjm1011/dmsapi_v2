object DM1: TDM1
  OnCreate = DataModuleCreate
  Height = 480
  Width = 705
  object UniConnection1: TUniConnection
    ProviderName = 'PostgreSQL'
    Port = 5432
    Database = 'WFDB1'
    PoolingOptions.Validate = True
    Pooling = True
    Username = 'wfcch'
    Server = 'localhost'
    Connected = True
    LoginPrompt = False
    Left = 288
    Top = 112
    EncryptedPassword = 'CDFFCBFFC6FFCDFFCDFFCFFFCFFFCFFF88FF99FF9CFF9CFF97FF'
  end
  object PostgreSQLUniProvider1: TPostgreSQLUniProvider
    Left = 288
    Top = 56
  end
  object UniQuery1: TUniQuery
    Connection = UniConnection1
    SQL.Strings = (
      'select * from wf_users '
      ' where usr_uid = '#39'11053'#39' '
      '   and usr_pwd = '#39'0D2F28FBFB3C845930A1CBA0672950B1'#39
      '   and usr_dc  = '#39'N'#39)
    Left = 288
    Top = 168
  end
end
