# Chapter 1 narrative and playtest notes

## Name-story approach
The opening presents the Ranohira name story as a place-based tradition, not a made-up legend or a claim that every account agrees. Raymond Decary's account, reproduced as *Histoire de Ranohira et de ses habitants* (collected at Ranohira), describes a stream flowing from Isalo toward the Manamaty, bordered by forest where hira (ring-tailed lemurs) lived; the stream and then a nearby Bara settlement took the name Ranohira. Madagascar National Parks also records an explanation glossing Ranohira as “water of the hira.” The game explicitly calls its adventure dramatized and acknowledges that accounts differ.

References consulted:
- Raymond Decary account reproduction: https://agir-avec-madagascar.over-blog.com/histoire-de-ranohira-et-de-ses-habitants-raymond-decary
- Madagascar National Parks / Protected Areas: https://protectedareas.mg/landscape/show/59

## What changed
- First boot now opens with the chapter premise, cultural context, control primer and an explicit dramatization disclaimer. Enter/click starts play.
- Chapter ending ties the player's adventure back to the name-story rather than ending on a generic placeholder.
- Input setup no longer returns early if one action already exists, which could leave later actions (including jump/run/attack) unbound in projects with partial InputMap configuration.

## Validation
`git diff --check` passes. Godot is not installed in this environment, so the scene could not be launched here; please run it in Godot 4.7+ and verify the intro panel layout, pickup progression, fosa encounter and clearing trigger at 1280x720 and a smaller window size.
