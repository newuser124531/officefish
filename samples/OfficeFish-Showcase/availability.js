// Update the availability shown beside each field session.
const placeLabel = (capacity, booked) => {
  const available = capacity - booked;
  if (available === 0) return "Fully booked";
  return available === 1 ? "1 place free" : available + " places free";
};

document.querySelectorAll("[data-capacity]").forEach((row) => {
  const { capacity, booked } = row.dataset;
  const label = row.querySelector(".availability");
  label.textContent = placeLabel(Number(capacity), Number(booked));
});
