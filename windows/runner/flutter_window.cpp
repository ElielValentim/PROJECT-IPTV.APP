#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

namespace {

// Lê um texto do registro (HKLM, visão de 64 bits). Vazio se não existir.
std::string LerRegistro(const wchar_t* chave, const wchar_t* valor) {
  wchar_t buffer[512];
  DWORD tamanho = sizeof(buffer);
  LSTATUS r = ::RegGetValueW(HKEY_LOCAL_MACHINE, chave, valor,
                             RRF_RT_REG_SZ | RRF_SUBKEY_WOW6464KEY, nullptr,
                             buffer, &tamanho);
  if (r != ERROR_SUCCESS) return std::string();
  return Utf8FromUtf16(buffer);
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  // device_id estável no Windows: o MachineGuid só passa para o Dart, que faz
  // o hash (sha256 com prefixo); o valor cru não é gravado em lugar nenhum.
  // modelo: fabricante e modelo do BIOS (nunca o nome do computador).
  canal_aparelho_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "br.com.vnexustv/aparelho",
      &flutter::StandardMethodCodec::GetInstance());
  canal_aparelho_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "machineGuid") {
          std::string guid =
              LerRegistro(L"SOFTWARE\\Microsoft\\Cryptography", L"MachineGuid");
          if (guid.empty()) {
            result->Success();
          } else {
            result->Success(flutter::EncodableValue(guid));
          }
        } else if (call.method_name() == "modelo") {
          const wchar_t* bios = L"HARDWARE\\DESCRIPTION\\System\\BIOS";
          flutter::EncodableMap mapa;
          mapa[flutter::EncodableValue("fabricante")] =
              flutter::EncodableValue(LerRegistro(bios, L"SystemManufacturer"));
          mapa[flutter::EncodableValue("modelo")] =
              flutter::EncodableValue(LerRegistro(bios, L"SystemProductName"));
          result->Success(flutter::EncodableValue(mapa));
        } else {
          result->NotImplemented();
        }
      });

  // Tela cheia da janela no player.
  canal_janela_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "br.com.vnexustv/janela",
      &flutter::StandardMethodCodec::GetInstance());
  canal_janela_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "telaCheia") {
          bool ligar = false;
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          if (args) {
            auto it = args->find(flutter::EncodableValue("ligar"));
            if (it != args->end()) {
              if (const bool* b = std::get_if<bool>(&it->second)) ligar = *b;
            }
          }
          DefinirTelaCheia(ligar);
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::DefinirTelaCheia(bool ligar) {
  HWND janela = GetHandle();
  if (!janela || ligar == tela_cheia_) return;
  if (ligar) {
    estilo_salvo_ = ::GetWindowLong(janela, GWL_STYLE);
    ::GetWindowRect(janela, &rect_salvo_);
    MONITORINFO info = {sizeof(info)};
    ::GetMonitorInfo(::MonitorFromWindow(janela, MONITOR_DEFAULTTONEAREST), &info);
    ::SetWindowLong(janela, GWL_STYLE, estilo_salvo_ & ~WS_OVERLAPPEDWINDOW);
    ::SetWindowPos(janela, HWND_TOP, info.rcMonitor.left, info.rcMonitor.top,
                   info.rcMonitor.right - info.rcMonitor.left,
                   info.rcMonitor.bottom - info.rcMonitor.top,
                   SWP_NOOWNERZORDER | SWP_FRAMECHANGED);
  } else {
    ::SetWindowLong(janela, GWL_STYLE, estilo_salvo_);
    ::SetWindowPos(janela, nullptr, rect_salvo_.left, rect_salvo_.top,
                   rect_salvo_.right - rect_salvo_.left,
                   rect_salvo_.bottom - rect_salvo_.top,
                   SWP_NOZORDER | SWP_NOOWNERZORDER | SWP_FRAMECHANGED);
  }
  tela_cheia_ = ligar;
}

void FlutterWindow::OnDestroy() {
  canal_aparelho_ = nullptr;
  canal_janela_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
