// The last line has a missing closing parenthesis.
const sessions = [
  { site: "North Jetty", capacity: 8, booked: 6 },
  { site: "Saltmarsh Loop", capacity: 10, booked: 8 },
  { site: "Lighthouse Steps", capacity: 8, booked: 8 },
];

const nearby = sessions.filter(({ capacity, booked }) => booked < capacity);
console.log(nearby.map(({ site }) => site)
