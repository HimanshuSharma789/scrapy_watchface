import Toybox.Application;
import Toybox.WatchUi;

class ScrapyApp extends Application.AppBase {
    hidden var view as ScrapyView?;
    function initialize() { AppBase.initialize(); }
    function getInitialView() {
        view = new ScrapyView();
        return [view];
    }
    function onSettingsChanged() as Void {
        if (view != null) { view.loadSettings(); }
        WatchUi.requestUpdate();
    }
}
