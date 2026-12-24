# Wiki text for real roads, addresses and turn by turn (held)

**Held.** Nothing here is published. It goes on the [wiki](https://github.com/k12stack/k12-stack/wiki) at the release, step 8 of
`2026-12-24-transportation-real-roads-release.md`, so the wiki, the app, the demo and the website say the same thing on the same day.
Written to the wiki's own rules (About this wiki): plain words, no counts or dates that change, no real district.

## 1. A new page, "Bus roads and distance"

# Bus roads and distance

This page is for a transportation office. It covers how K12 Stack finds how far a student lives from school, and how it writes down the way each bus drives.

## How far a student lives from school

**Transportation, Riders, Homes and distance.** Pick a campus and press two buttons:

- **Place homes** finds each rider's address in your district's own address book.
- **Measure homes** works out the shortest way from the campus landmark along public roads.

Then a person decides. One person records the riders who live two miles or more, and a second person confirms them. The system never says that a student counts for State funding.

**Some homes are always left to a person.** Press **Who to look at** to see why:

- the distance is close to two miles
- the home is on a private road, or far from any road on the map
- the address was not found, or was placed between two neighbors
- the road map no longer agrees with what was confirmed

That list gives names and reasons. It never shows where a home is. A home opens one rider at a time, with a reason that is kept.

## Your roads and addresses stay in your district

**Transportation, Map, Roads and addresses.** Your technology office loads two public files from a computer in the district: a road map, and your county's or 9-1-1 district's address points. Nothing changes until a person puts one in use.

**No home and no student address is sent to a map company.** Homes are placed and measured inside your district's own database.

A road map can be wrong. Compare a few distances with a drive you know before you rely on it.

## Finding a stop

When you add or change a stop, type an address or a corner, such as "Elm St and 3rd St", and press **Find it**. Check the point on the map before you save.

## Turn by turn

**Transportation, Stops and routes, Turn by turn.** K12 Stack writes each bus's day, from where it is parked and back, with every turn and its miles. You can read it, print it and see it on a map.

- When a route changes, you write a new description and the earlier one is kept.
- It knows one-way roads. It does not know every turn that isn't allowed, low bridges, closed roads or traffic. **A person checks it before a bus drives it.**
- Once someone says how they checked it, its miles go on the route's line of the State worksheet.

It is a page to read before or after a run, not a guide for a driver who is moving.

## On the website and on the phone

Both have all of these screens. Getting the setup code to load a new road map is on the website only, because that work is done on a computer.

## See it in the demo

- Choose the **Routing Specialist**, open **Transportation**, then **Riders**, and press **Homes and distance**.
- Open **Stops and routes**, then **Turn by turn**, and open the first route.
- Choose the **Director of Transportation** to confirm what someone else recorded.

The demo's roads, homes and addresses are made up. They are on no real map.

## 2. Lines for other pages

| Page | Change |
|---|---|
| `_Sidebar` | Under **How it works**, add: [Bus roads and distance](https://github.com/k12stack/k12-stack/wiki/Bus-roads-and-distance) |
| Find your stack | The Transportation row ends: "As the Routing Specialist, assign a rider, then open their stop: it asks why. Then see how far each campus's riders live on Homes and distance" |
| Set up your own copy | In "Everything else", after "the transportation sheets", add: ", including one for home points" |
| Words we use | **Campus landmark:** the one spot at a school that every distance is measured from, such as the front door flagpole |

## 3. The website, k12stack.org

It is in another repository and was not read for this. One line, if Transportation is described there: "Measures each student's distance to school on your own road map, and writes each bus route turn by turn. No student's address leaves your district."
