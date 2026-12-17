-- Starting settings for the guest page (from the handover's data/settings.json).
-- Run once after schema.sql. It does nothing if settings already exist,
-- so it never overwrites what you later save in Admin -> Settings.
-- Guests pay after the team confirms on WhatsApp, so there is no UPI ID here.

insert into public.settings (id, data) values (1, $set${
 "name": "Bay Pristine",
 "tagline": "A two-bedroom pool villa with sunset and backwater views",
 "location": "ECR, Chennai",
 "mapsLink": "https://maps.app.goo.gl/3trXEVrhjqeMoBce8",
 "description": "Escape to Bay Pristine, Fomra Housing's hidden gem tucked near serene backwaters. This two-bedroom villa is your ticket to relaxation, with attached bathrooms and balconies for each room. A fully equipped kitchen and dining area invite culinary adventures or lively game nights, while the spacious lounge blends indoor comfort with outdoor allure. With free Wi-Fi, bikes for exploring, a play area for the kids, and a ground for volleyball and throwball, boredom is not an option. And parking? It's free.",
 "facts": [
  "2 bedrooms, attached baths",
  "Private pool",
  "Backwater views",
  "About 80 km from Chennai"
 ],
 "glance": [
  "2-bedroom villa with attached bathrooms and balconies, about 80 km from the city",
  "Kitchen and dining area",
  "Huge outdoor pool with incredible sunset and backwater views",
  "Free on-site parking and Wi-Fi",
  "Kids play area, volleyball and throwball ground, cycles on site"
 ],
 "amenities": [
  "Air conditioning",
  "Free Wi-Fi",
  "Housekeeping",
  "Hot water",
  "Kitchenette",
  "Swimming pool",
  "Attached bathrooms",
  "Kitchen appliances",
  "Kitchen cutlery",
  "Power back-up",
  "Carrom board",
  "Throwball ground",
  "Kids play area",
  "Volleyball ground",
  "Free parking",
  "Cycles",
  "Garden",
  "Backwater view"
 ],
 "weekday": 12000,
 "weekend": 17000,
 "weekendDays": [
  4,
  5,
  6
 ],
 "baseGuests": 6,
 "maxGuests": 40,
 "freeKidAge": 5,
 "extraGuest": 1000,
 "gstPct": 18,
 "deposit": 5000,
 "depositWhen": "advance",
 "depositNote": "Refunded within 2 days of check-out if there is no damage.",
 "foodPrice": 1000,
 "advancePct": 100,
 "minNights": 1,
 "holdHours": 6,
 "checkinTime": "2:00 PM",
 "checkoutTime": "11:00 AM",
 "rules": [
  "Every adult shows a valid photo ID at check-in",
  "No loud music after 10 PM",
  "No visitors allowed",
  "Children must be watched near the pool at all times"
 ],
 "faq": [
  {
   "q": "How far is it from Chennai?",
   "a": "About 80 km from the city, on ECR."
  },
  {
   "q": "Is parking free?",
   "a": "Yes, there is free parking on site."
  },
  {
   "q": "Is there Wi-Fi?",
   "a": "Yes, free Wi-Fi throughout the villa."
  },
  {
   "q": "How do weekday and weekend prices work?",
   "a": "Nights with a Sunday to Wednesday check-in are ₹12,000. Nights with a Thursday to Saturday check-in are ₹17,000. Both include up to 6 guests aged 6 and up, each extra guest is ₹1,000 a night, kids aged 5 and under are free, and 18% GST is added."
  },
  {
   "q": "Is there a security deposit?",
   "a": "Yes, ₹5,000. It is refunded within 2 days of check-out if there is no damage."
  },
  {
   "q": "Is food available?",
   "a": "Yes, at ₹1,000 per person per day plus 18% GST, for each guest aged 6 and up. Tick the food option when you pick your dates and it is added to the total."
  },
  {
   "q": "Can we cook?",
   "a": "Yes. The kitchen has appliances and cutlery."
  },
  {
   "q": "What is there for kids?",
   "a": "A play area, cycles, and a volleyball and throwball ground."
  },
  {
   "q": "What if I need to cancel?",
   "a": "Full refund of the advance if you cancel 7 days before check-in, 50% up to 3 days before, and no refund after that."
  },
  {
   "q": "Do kids pay?",
   "a": "Kids aged 5 and under stay free. Older kids count as guests."
  },
  {
   "q": "How do I pay?",
   "a": "Send a booking request here. We will message you on WhatsApp to confirm your dates and share the payment details."
  }
 ],
 "upiId": "",
 "payeeName": "Bay Pristine",
 "gpayNumber": "",
 "qrMode": "auto",
 "qrImage": null,
 "ownerWhatsapp": "99419 82000",
 "phone": "+91 99419 82000",
 "instagram": "fomrabaypristine",
 "replyTime": "within 30 minutes (9 AM to 9 PM)",
 "photos": [
  {
   "url": "photos/01-sunset-deck.jpg",
   "caption": "Sunset over the backwaters from the deck",
   "group": "Pool and outdoor lounge"
  },
  {
   "url": "photos/02-pool-villa.jpg",
   "caption": "The pool and the villa",
   "group": "Pool and outdoor lounge"
  },
  {
   "url": "photos/03-open-lounge.jpg",
   "caption": "Open-air lounge",
   "group": "Entrance and outdoor living"
  },
  {
   "url": "photos/04-kitchen-living.jpg",
   "caption": "Kitchen, dining and lounge",
   "group": "Kitchen and dining"
  },
  {
   "url": "photos/05-bedroom-one.jpg",
   "caption": "Bedroom one",
   "group": "Bedroom one"
  },
  {
   "url": "photos/06-bedroom-two.jpg",
   "caption": "Bedroom two",
   "group": "Bedroom two"
  },
  {
   "url": "photos/07-pool-backwater.jpg",
   "caption": "Pool with backwater views",
   "group": "Pool and outdoor lounge"
  },
  {
   "url": "photos/08-aerial.jpg",
   "caption": "The villa and pool from above",
   "group": "Pool and outdoor lounge"
  },
  {
   "url": "photos/09-pool-deck.jpg",
   "caption": "Poolside deck",
   "group": "Pool and outdoor lounge"
  },
  {
   "url": "photos/10-evening-lounge.jpg",
   "caption": "Outdoor lounge in the evening",
   "group": "Pool and outdoor lounge"
  },
  {
   "url": "photos/11-night-swim.jpg",
   "caption": "A night swim",
   "group": "Pool and outdoor lounge"
  },
  {
   "url": "photos/12-entrance-courtyard.jpg",
   "caption": "Entrance courtyard",
   "group": "Entrance and outdoor living"
  },
  {
   "url": "photos/13-outdoor-seating.jpg",
   "caption": "Shaded outdoor seating",
   "group": "Entrance and outdoor living"
  },
  {
   "url": "photos/14-front-door.jpg",
   "caption": "Front entrance",
   "group": "Entrance and outdoor living"
  },
  {
   "url": "photos/15-kitchenette.jpg",
   "caption": "Kitchenette with fridge and cutlery",
   "group": "Kitchen and dining"
  },
  {
   "url": "photos/16-lounge.jpg",
   "caption": "Lounge",
   "group": "Kitchen and dining"
  },
  {
   "url": "photos/17-carrom.jpg",
   "caption": "Carrom by the window",
   "group": "Kitchen and dining"
  },
  {
   "url": "photos/18-bedroom-one-sofa.jpg",
   "caption": "Sofa corner in bedroom one",
   "group": "Bedroom one"
  },
  {
   "url": "photos/19-bedroom-one-tv.jpg",
   "caption": "TV wall in bedroom one",
   "group": "Bedroom one"
  },
  {
   "url": "photos/20-bedroom-two-bed.jpg",
   "caption": "Bedroom two headboard",
   "group": "Bedroom two"
  },
  {
   "url": "photos/21-bedroom-two-window.jpg",
   "caption": "Bedroom two windows",
   "group": "Bedroom two"
  },
  {
   "url": "photos/22-cycles.jpg",
   "caption": "Cycles for exploring",
   "group": "Other amenities"
  },
  {
   "url": "photos/23-play-area.jpg",
   "caption": "Kids play area",
   "group": "Other amenities"
  },
  {
   "url": "photos/24-volleyball.jpg",
   "caption": "Volleyball ground",
   "group": "Other amenities"
  }
 ],
 "tplOwner": "Hi, I have sent a booking request for {villa}.\nBooking: {code}\n{checkin} to {checkout} ({nights} nights), {guests} guests\nTotal with GST: ₹{total}\nName: {name}",
 "tplGuest": "Hi {name}, your booking at {villa} is confirmed ✅\nBooking: {code}\nCheck-in: {checkin}, from {checkinTime}\nCheck-out: {checkout}, by {checkoutTime}\nGuests: {guests} · Food: {food}\nTotal with GST: ₹{total}\nPaid: ₹{advance}{dueLine}\nSecurity deposit: ₹{deposit}, refunded within 2 days of check-out if there is no damage\nLocation: {maps}\nSee you soon!",
 "tplGroup": "{name}\n{phone}\nCheck in: {checkin} - {checkinTime}\nCheck out: {checkout} - {checkoutTime}\nGuests: {guests}\nPets: {pets}\nFood: {food}\nTotal: ₹{total}\nSecurity deposit: ₹{deposit}. {depositNote}\nAmount received: ₹{advance}{dueLine}\nBooking: {code}",
 "tplReject": "Hi {name}, about your booking request {code} ({checkin} to {checkout}): we could not confirm it yet. Please reply here so we can sort it out.",
 "updatedAt": 0
}$set$::jsonb)
on conflict (id) do nothing;
