object WebModule1: TWebModule1
  Actions = <
    item
      Default = True
      Name = 'DefaultHandler'
      PathInfo = '/'
      OnAction = WebModule1DefaultHandlerAction
    end
    item
      Name = 'act_login'
      PathInfo = '/login'
      OnAction = WebModule1act_loginAction
    end
    item
      Name = 'act_Test'
      PathInfo = '/test'
      OnAction = WebModule1act_TestAction
    end>
  Height = 230
  Width = 415
end
