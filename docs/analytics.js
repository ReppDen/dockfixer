// Anonymous visit statistics for this site, in the same PostHog project as
// the app's statistics: the app sends its own named events, the site sends
// $pageview, $pageleave (with scroll depth) and site_click, so they do not mix.
//
// Cookieless: nothing is stored in the browser, so no cookie banner is
// needed; PostHog counts unique visitors with a hash made on its servers.
// That mode must also be switched on in the project settings (Web analytics
// → Cookieless tracking), or PostHog drops these events.
!function(t,e){var o,n,p,r;e.__SV||(window.posthog=e,e._i=[],e.init=function(i,s,a){function g(t,e){var o=e.split(".");2==o.length&&(t=t[o[0]],e=o[1]),t[e]=function(){t.push([e].concat(Array.prototype.slice.call(arguments,0)))}}(p=t.createElement("script")).type="text/javascript",p.crossOrigin="anonymous",p.async=!0,p.src=s.api_host.replace(".i.posthog.com","-assets.i.posthog.com")+"/static/array.js",(r=t.getElementsByTagName("script")[0]).parentNode.insertBefore(p,r);var u=e;for(void 0!==a?u=e[a]=[]:a="posthog",u.people=u.people||[],Object.defineProperty(u,"toString",{configurable:!0,enumerable:!0,writable:!0,value:function(t){var e="posthog";return"posthog"!==a&&(e+="."+a),t||(e+=" (stub)"),e}}),Object.defineProperty(u.people,"toString",{configurable:!0,enumerable:!0,writable:!0,value:function(){return u.toString(1)+".people (stub)"}}),o="init capture register register_once register_for_session unregister unregister_for_session getFeatureFlag getFeatureFlagResult isFeatureEnabled reloadFeatureFlags updateEarlyAccessFeatureEnrollment getEarlyAccessFeatures on onFeatureFlags onSessionId getSurveys getActiveMatchingSurveys renderSurvey canRenderSurvey getNextSurveyStep identify setPersonProperties group resetGroups setPersonPropertiesForFlags resetPersonPropertiesForFlags setGroupPropertiesForFlags resetGroupPropertiesForFlags reset get_distinct_id getGroups get_session_id get_session_replay_url alias set_config startSessionRecording stopSessionRecording sessionRecordingStarted captureException loadToolbar get_property getSessionProperty createPersonProfile opt_in_capturing opt_out_capturing has_opted_in_capturing has_opted_out_capturing clear_opt_in_out_capturing debug".split(" "),n=0;n<o.length;n++)g(u,o[n]);e._i.push([i,s,a])},e.__SV=1)}(document,window.posthog||[]);

posthog.init("phc_ubTuirmJJh33LqB2sr89Ke9zrVWDF7VJqmxyhmdFGDFz", {
  api_host: "https://eu.i.posthog.com",
  defaults: "2026-08-30",
  cookieless_mode: "always",
  person_profiles: "never",
  disable_session_recording: true,
});

// Every link marked data-track sends one site_click event named by it, so
// "how many pressed Download" is one filter instead of a search through
// autocaptured clicks.
document.addEventListener("click", function (event) {
  var link = event.target.closest && event.target.closest("[data-track]");
  if (link) posthog.capture("site_click", { button: link.getAttribute("data-track") });
});
