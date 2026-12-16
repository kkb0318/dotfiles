{
  targets.darwin.defaults."com.knollsoft.Rectangle" =
    builtins.fromJSON (builtins.readFile ./defaults.json);
}
