unit uMain;

{$mode objfpc}{$H+}
{$WARN 5057 OFF}

interface

uses
    Classes, SysUtils, Forms, Controls, Graphics, Dialogs,
    StdCtrls, ExtCtrls, ssockets;

type

    { TClientThread }
    TClientThread = class(TThread)
    private
        FSocket: TSocketStream;
        FLog: TMemo;
        FMensagem: string;
        FClienteID: string;
        procedure ExibirLog;
    protected
        procedure Execute; override;
    public
        constructor Create(ASocket: TSocketStream; ALog: TMemo);
    end;

    { TServidorThread }
    TServidorThread = class(TThread)
    private
        FPorta: integer;
        FLog: TMemo;
        FServidor: TInetServer;
        FMensagem: string;
        procedure ExibirLog;
        procedure OnClientConnect(Sender: TObject; Data: TSocketStream);
    protected
        procedure Execute; override;
    public
        constructor Create(APorta: integer; ALog: TMemo);
        destructor Destroy; override;
        procedure Parar;
    end;

    { TForm1 }
    TForm1 = class(TForm)
        lblPorta: TLabel;
        edtPorta: TEdit;
        btnIniciar: TButton;
        btnParar: TButton;
        memLog: TMemo;
        Panel1: TPanel;
        Panel2: TPanel;
        procedure btnIniciarClick(Sender: TObject);
        procedure btnPararClick(Sender: TObject);
        procedure FormDestroy(Sender: TObject);
    private
        FServidor: TServidorThread;
        procedure LogMsg(const Msg: string);
    public
    end;

var
    Form1: TForm1;

implementation

{$R *.lfm}

{ TClientThread }

constructor TClientThread.Create(ASocket: TSocketStream; ALog: TMemo);
begin
    inherited Create(False);
    FSocket := ASocket;
    FLog := ALog;
    FClienteID := 'Cliente-' + IntToStr(ASocket.Handle);
    FreeOnTerminate := True;
end;

procedure TClientThread.ExibirLog;
begin
    FLog.Lines.Add(FormatDateTime('[hh:nn:ss] ', Now) + FMensagem);
end;

procedure TClientThread.Execute;
var
    RawBuf: array[0..1023] of byte;
    Lidos: integer;
    Buffer, Resposta: string;
begin
    FMensagem := FClienteID + ' conectado.';
    Synchronize(@ExibirLog);
      try
        while not Terminated do
          begin
            FillChar(RawBuf[0], SizeOf(RawBuf), 0);
            Lidos := FSocket.Read(RawBuf[0], SizeOf(RawBuf) - 1);
            if Lidos <= 0 then Break;
            SetString(Buffer, PChar(@RawBuf[0]), Lidos);
            Buffer := Trim(Buffer);
            FMensagem := FClienteID + ' >> ' + Buffer;
            Synchronize(@ExibirLog);
            Resposta := 'OK' + #13#10;
            FSocket.Write(Resposta[1], Length(Resposta));
          end;
      except
        on E: Exception do
          begin
            FMensagem := 'Erro [' + FClienteID + ']: ' + E.Message;
            Synchronize(@ExibirLog);
          end;
      end;
    FMensagem := FClienteID + ' desconectado.';
    Synchronize(@ExibirLog);
    FSocket.Free;
end;

{ TServidorThread }

constructor TServidorThread.Create(APorta: integer; ALog: TMemo);
begin
    inherited Create(False);
    FPorta := APorta;
    FLog := ALog;
    FServidor := nil;
    FreeOnTerminate := False;
end;

destructor TServidorThread.Destroy;
begin
    if Assigned(FServidor) then
        FServidor.Free;
    inherited;
end;

procedure TServidorThread.ExibirLog;
begin
    FLog.Lines.Add(FormatDateTime('[hh:nn:ss] ', Now) + FMensagem);
end;

procedure TServidorThread.OnClientConnect(Sender: TObject; Data: TSocketStream);
begin
    TClientThread.Create(Data, FLog);
    FMensagem := 'Novo dispositivo conectado.';
    Synchronize(@ExibirLog);
end;

procedure TServidorThread.Parar;
begin
    if Assigned(FServidor) then
        FServidor.StopAccepting(False);
end;

procedure TServidorThread.Execute;
begin
      try
        FServidor := TInetServer.Create(FPorta);
        FServidor.MaxConnections := -1;
        FServidor.AcceptIdleTimeOut := 500;
        FServidor.OnConnect := @OnClientConnect;
        FServidor.Bind;
        FServidor.Listen;
        FMensagem := 'Servidor IoT escutando na porta ' + IntToStr(FPorta);
        Synchronize(@ExibirLog);
        FServidor.StartAccepting;
      except
        on E: Exception do
          begin
            FMensagem := 'Erro no servidor: ' + E.Message;
            Synchronize(@ExibirLog);
          end;
      end;
    FMensagem := 'Servidor encerrado.';
    Synchronize(@ExibirLog);
end;

{ TForm1 }

procedure TForm1.LogMsg(const Msg: string);
begin
    memLog.Lines.Add(FormatDateTime('[hh:nn:ss] ', Now) + Msg);
end;

procedure TForm1.btnIniciarClick(Sender: TObject);
var
    Porta: integer;
begin
    if not TryStrToInt(edtPorta.Text, Porta) then
      begin
        ShowMessage('Digite uma porta válida!');
        Exit;
      end;
    FServidor := TServidorThread.Create(Porta, memLog);
    btnIniciar.Enabled := False;
    btnParar.Enabled := True;
    edtPorta.Enabled := False;
end;

procedure TForm1.btnPararClick(Sender: TObject);
begin
    if Assigned(FServidor) then
      begin
        FServidor.Parar;
        FServidor.WaitFor;
        FreeAndNil(FServidor);
      end;
    btnIniciar.Enabled := True;
    btnParar.Enabled := False;
    edtPorta.Enabled := True;
end;

procedure TForm1.FormDestroy(Sender: TObject);
begin
    if Assigned(FServidor) then
      begin
        FServidor.Parar;
        FServidor.WaitFor;
        FreeAndNil(FServidor);
      end;
end;

end.
