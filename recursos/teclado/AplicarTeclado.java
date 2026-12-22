import android.view.InputDevice;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.util.List;

/**
 * Escolhe o layout do teclado fisico do aparelho (o mesmo que "Configuracoes > Sistema > Teclado > Teclado fisico"), sem root e sem tela.
 * Roda como o usuario "shell" do adb, que tem a permissao SET_KEYBOARD_LAYOUT:
 *   adb shell CLASSPATH=/data/local/tmp/aplicar-teclado.jar app_process / AplicarTeclado br.com.informa.teclado
 * O Android guarda a escolha por teclado fisico e por idioma do teclado na tela, entao ela e gravada para todas as combinacoes ligadas
 * naquele momento: rode depois de trocar o idioma do sistema.
 */
public class AplicarTeclado {
    static Object chamar(Object alvo, Class<?> tipo, String nome, Object... args) throws Exception {
        for (Method m : tipo.getMethods())
            if (m.getName().equals(nome) && m.getParameterTypes().length == args.length) return m.invoke(alvo, args);
        StringBuilder s = new StringBuilder("sem " + nome + "/" + args.length + ":");
        for (Method m : tipo.getMethods()) if (m.getName().contains("eyboardLayout") || m.getName().contains("InputMethod")) s.append("\n  ").append(m);
        throw new NoSuchMethodException(s.toString());
    }
    static Object servico(String nome, String interfaceAidl) throws Exception {
        Object b = Class.forName("android.os.ServiceManager").getMethod("getService", String.class).invoke(null, nome);
        return Class.forName(interfaceAidl + "$Stub").getMethod("asInterface", Class.forName("android.os.IBinder")).invoke(null, b);
    }
    /** Conforme a versao, o Android devolve uma lista comum ou uma embrulhada (InputMethodInfoSafeList, InputMethodSubtypeSafeList). */
    static List<?> lista(Object o) throws Exception {
        return o instanceof List ? (List<?>) o : (List<?>) o.getClass().getMethod("extractFrom", o.getClass()).invoke(null, o);
    }
    public static void main(String[] args) throws Exception {
        try {
            Class<?> tIn = Class.forName("android.hardware.input.IInputManager"), tIme = Class.forName("com.android.internal.view.IInputMethodManager");
            Object in = servico("input", tIn.getName()), ime = servico("input_method", tIme.getName());
            String layout = null;
            for (Object l : (Object[]) chamar(in, tIn, "getKeyboardLayouts")) {
                String d = (String) l.getClass().getMethod("getDescriptor").invoke(l);
                if (d.startsWith(args[0] + "/")) layout = d;
            }
            if (layout == null) { System.err.println("layout nao encontrado: " + args[0]); System.exit(2); }
            List<?> imes = lista(chamar(ime, tIme, "getEnabledInputMethodList", 0));
            int n = 0, certos = 0;
            for (int id : (int[]) chamar(in, tIn, "getInputDeviceIds")) {
                InputDevice t = (InputDevice) chamar(in, tIn, "getInputDevice", id);
                if (t == null || t.isVirtual() || t.getKeyboardType() != InputDevice.KEYBOARD_TYPE_ALPHABETIC) continue;
                Object quem = InputDevice.class.getMethod("getIdentifier").invoke(t);
                for (Object i : imes) {
                    Object imeId = i.getClass().getMethod("getId").invoke(i);
                    for (Object s : lista(chamar(ime, tIme, "getEnabledInputMethodSubtypeList", imeId, true, 0))) {
                        chamar(in, tIn, "setKeyboardLayoutForInputDevice", quem, 0, i, s, layout);
                        Object r = chamar(in, tIn, "getKeyboardLayoutForInputDevice", quem, 0, i, s);
                        String lido = r == null ? null : r instanceof String ? (String) r : (String) r.getClass().getMethod("getLayoutDescriptor").invoke(r);
                        n++; if (layout.equals(lido)) certos++;
                    }
                }
            }
            System.out.println((n > 0 && n == certos ? "ok" : "falhou") + " teclado=" + layout + " aplicados=" + certos + "/" + n);
        } catch (Throwable e) {     // sem isto o Android so mostra "Killed"
            System.err.println("falhou: " + (e instanceof InvocationTargetException ? e.getCause() : e));
            System.exit(3);
        }
        System.exit(0);
    }
}
