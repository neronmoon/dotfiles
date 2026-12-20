-- Turn the built-in panel off when the lid closes (see ~/.local/bin/lid-switch).
for _, sw in ipairs({ "Lid Switch", "Apple SMC power/lid events" }) do
  o.rebind("switch:on:" .. sw, nil, os.getenv("HOME") .. "/.local/bin/lid-switch close", { locked = true })
  o.rebind("switch:off:" .. sw, nil, os.getenv("HOME") .. "/.local/bin/lid-switch open", { locked = true })
end
