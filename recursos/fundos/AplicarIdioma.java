import android.content.res.Configuration;
import android.os.LocaleList;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.util.Locale;

/**
 * Troca o idioma do sistema do aparelho (o mesmo que "Configuracoes > Sistema > Idiomas"), sem root e sem mexer na interface.
 * Roda como o usuario "shell" do adb, que tem a permissao CHANGE_CONFIGURATION:
 *   adb shell CLASSPATH=/data/local/tmp/aplicar-idioma.jar app_process / AplicarIdioma pt-BR,en-US
 * O primeiro idioma da lista e o do sistema; os seguintes entram como alternativa para o que nao estiver traduzido.
 * A mudanca e gravada (configuracao persistente) e sobrevive ao reinicio do aparelho.
 */
public class AplicarIdioma {
    public static void main(String[] args) throws Exception {
        if (args.length < 1) { System.err.println("uso: AplicarIdioma pt-BR[,en-US]"); System.exit(2); }
        String[] tags = args[0].split(",");
        Locale[] locais = new Locale[tags.length];
        for (int i = 0; i < tags.length; i++) locais[i] = Locale.forLanguageTag(tags[i].trim());

        Class<?> gerente = Class.forName("android.app.ActivityManager");
        Object am = gerente.getMethod("getService").invoke(null);
        Class<?> interfaceAm = Class.forName("android.app.IActivityManager");

        Configuration cfg = (Configuration) interfaceAm.getMethod("getConfiguration").invoke(am);
        cfg.setLocales(new LocaleList(locais));
        // Marca como escolha da pessoa (o Android nao a desfaz sozinho). O campo e escondido da API publica: reflexao.
        Configuration.class.getField("userSetLocale").setBoolean(cfg, true);

        try {
            Method m;
            try {
                m = interfaceAm.getMethod("updatePersistentConfiguration", Configuration.class);
                m.invoke(am, cfg);
            } catch (NoSuchMethodException e) {
                // Versoes novas so trazem a variante que informa quem esta pedindo.
                m = interfaceAm.getMethod("updatePersistentConfigurationWithAttribution", Configuration.class, String.class, String.class);
                m.invoke(am, cfg, "com.android.shell", null);
            }
        } catch (InvocationTargetException e) {
            System.err.println("o Android recusou: " + e.getCause());
            System.exit(3);
        }
        Configuration depois = (Configuration) interfaceAm.getMethod("getConfiguration").invoke(am);
        System.out.println("ok idioma=" + depois.getLocales().toLanguageTags());
        System.exit(0);
    }
}
