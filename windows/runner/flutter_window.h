#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/encodable_value.h>

#include <memory>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // VNEXUS TV: canal do aparelho (machineGuid, modelo) e da janela (telaCheia).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> canal_aparelho_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> canal_janela_;

  // Tela cheia da janela: estilo e posição para voltar ao modo janela.
  bool tela_cheia_ = false;
  LONG estilo_salvo_ = 0;
  RECT rect_salvo_ = {};
  void DefinirTelaCheia(bool ligar);
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
