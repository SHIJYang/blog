#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <ole2.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  // File drag & drop (desktop_drop calls RegisterDragDrop) needs OLE to be
  // initialized on this thread. With CoInitializeEx alone the registration
  // fails silently, which shows up as "dropping a file does nothing".
  const HRESULT ole_result = ::OleInitialize(nullptr);
  const bool ole_initialized = SUCCEEDED(ole_result);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  // Start compact; the Dart side resizes the window per upload stage.
  Win32Window::Size size(380, 240);
  if (!window.Create(L"Markdown \u53d1\u5e03\u5668", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  if (ole_initialized) {
    ::OleUninitialize();
  }
  ::CoUninitialize();
  return EXIT_SUCCESS;
}
