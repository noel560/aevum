#include "SaturationEffect.h"

KWIN_EFFECT_FACTORY_SUPPORTED_ENABLED(SaturationEffect,
                                      "metadata.json",
                                      return SaturationEffect::supported();,
                                      return SaturationEffect::enabledByDefault();)

#include "plugin.moc"
