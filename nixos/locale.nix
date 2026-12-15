_: {
  time.timeZone = "America/New_York";

  i18n = {
    defaultLocale = "en_US.UTF-8";
    # Every LC_* not listed here is defaultLocale, and supportedLocales is
    # computed from these (plus C.UTF-8).
    extraLocaleSettings = {
      LC_MEASUREMENT = "es_ES.UTF-8";
      LC_TIME = "en_GB.UTF-8";
    };
  };
}
