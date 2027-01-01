// Animações do shell no ritmo do monitor mais rápido.
//
// Com mais de uma janela visível (sempre, no Caelestia), o Qt Quick não segue o vsync: anima por um
// temporizador de 1000 / (taxa da tela primária) ms, lido uma vez quando o shell sobe. A primária é
// a do notebook (60 Hz), então no monitor de 100 Hz tudo saía a ~62 quadros/s, em passos desiguais.
//
// Esta biblioteca entra por LD_PRELOAD só no shell (ver caelestia.nix) e faz a tela primária
// responder com a maior taxa entre os monitores conectados. As outras telas respondem a própria.
// Limite: um monitor mais rápido ligado depois só conta quando o shell reiniciar.
#include <QGuiApplication>
#include <QScreen>

#include <cstdlib>
#include <cstring>
#include <dlfcn.h>
#include <unistd.h>

// Substitui a função do QtGui; a original vem do RTLD_NEXT.
double QScreen::refreshRate() const {
    using Fn = double (*)(const QScreen*);
    static const auto original = reinterpret_cast<Fn>(dlsym(RTLD_NEXT, "_ZNK7QScreen11refreshRateEv"));
    if (!original)
        return 60;

    double rate = original(this);
    if (this == QGuiApplication::primaryScreen()) {
        for (const QScreen* screen : QGuiApplication::screens())
            rate = qMax(rate, original(screen));
    }
    return rate;
}

// Já carregada no Quickshell, sai do ambiente: os apps abertos pelo shell não a herdam. Antes dele,
// nos wrappers do Nix, o LD_PRELOAD precisa continuar.
__attribute__((constructor)) static void dropPreload() {
    char exe[4096];
    const ssize_t n = readlink("/proc/self/exe", exe, sizeof(exe) - 1);
    if (n <= 0)
        return;
    exe[n] = '\0';
    const char* name = strrchr(exe, '/');
    if (name && strcmp(name + 1, ".quickshell-wrapped") == 0)
        unsetenv("LD_PRELOAD");
}
