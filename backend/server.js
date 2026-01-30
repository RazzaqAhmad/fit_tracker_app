const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const multer = require('multer');
const path = require('path');
const fs = require('fs');

const app = express();

const uploadDir = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadDir)) {
    fs.mkdirSync(uploadDir);
}

app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use('/uploads', express.static(uploadDir));

mongoose.connect('mongodb://127.0.0.1:27017/fit_tracker')
    .then(() => console.log("Successfully connected to MongoDB!"))
    .catch(err => console.error("MongoDB connection error:", err));

const storage = multer.diskStorage({
    destination: (req, file, cb) => cb(null, 'uploads/'),
    filename: (req, file, cb) => {
        const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
        cb(null, uniqueSuffix + path.extname(file.originalname));
    }
});
const upload = multer({ storage: storage });

const counterSchema = new mongoose.Schema({
    id: { type: String, required: true },
    seq: { type: Number, default: 0 }
});
const Counter = mongoose.model('Counter', counterSchema);

const profileSchema = new mongoose.Schema({
    userId: { type: String, unique: true }, 
    fullName: String,
    age: Number,
    weight: Number,
    height: Number,
    fitnessGoal: String,
    profileImage: String,
    updatedAt: { type: Date, default: Date.now }
});
const Profile = mongoose.model('Profile', profileSchema);

const workoutSchema = new mongoose.Schema({
    userId: { type: String, required: true },
    exercise: { type: String, required: true },
    sets: { type: Number, required: true },
    reps: { type: Number, required: true },
    weight: { type: Number, required: true },
    duration: { type: Number, required: true },
    createdAt: { type: Date, default: Date.now }
});
const Workout = mongoose.model('Workout', workoutSchema);

async function getNextUserId() {
    const counter = await Counter.findOneAndUpdate(
        { id: "userId" },
        { $inc: { seq: 1 } },
        { new: true, upsert: true }
    );
    const year = new Date().getFullYear().toString().slice(-2);
    const sequence = counter.seq.toString().padStart(4, '0');
    return `${year}-fit-${sequence}`;
}app.post('/save-profile', upload.single('profileImage'), async (req, res) => {
    try {
        console.log("Incoming Data:", req.body); 
        let { userId, fullName, age, weight, height, fitnessGoal } = req.body;

        if (!userId || userId === "null" || userId === "" || userId === "undefined") {
            userId = await getNextUserId();
        }

        let updateData = { updatedAt: Date.now() };
        
        if (fullName && fullName !== "null") updateData.fullName = fullName;
        if (fitnessGoal && fitnessGoal !== "null") updateData.fitnessGoal = fitnessGoal;
        
        const parseNum = (val) => {
            const parsed = parseFloat(val);
            return isNaN(parsed) ? undefined : parsed;
        };

        if (age !== undefined) updateData.age = parseNum(age);
        if (weight !== undefined) updateData.weight = parseNum(weight);
        if (height !== undefined) updateData.height = parseNum(height);
        
        if (req.file) {
            updateData.profileImage = req.file.filename;
        }

        const profile = await Profile.findOneAndUpdate(
            { userId: userId }, 
            { $set: updateData }, 
            { new: true, upsert: true, runValidators: false }
        );

        console.log("Successfully saved profile for:", userId);
        res.status(200).json({ message: "Success", profile, userId: userId });

    } catch (err) {
        console.log("Error in save-profile route:", err);
        console.error("DETAILED SERVER ERROR:", err); 
        res.status(400).json({ error: "Failed to save profile", details: err.message });
    }
});
// GET PROFILE
app.get('/get-profile', async (req, res) => {
    try {
        const { userId } = req.query;
        const profile = await Profile.findOne({ userId });
        if (!profile) return res.status(404).json({ message: "Not found" });
        res.json(profile);
    } catch (err) {
        res.status(500).json({ error: "Error fetching profile" });
    }
});

// ADD WORKOUT
app.post('/add-workout', async (req, res) => {
    try {
        console.log("Incoming Workout Data:", req.body);

        const workoutData = {
            userId: req.body.userId || "GUEST",
            exercise: req.body.exercise || "Unknown Exercise",
            sets: parseInt(req.body.sets) || 0,
            reps: parseInt(req.body.reps) || 0,
            weight: parseInt(req.body.weight) || 0,
            duration: parseInt(req.body.duration) || 0
        };

        const newWorkout = new Workout(workoutData);
        await newWorkout.save();
        
        console.log("Workout Saved Successfully!");
        res.status(201).json(newWorkout);
    } catch (err) {
        console.error("Workout Save Error:", err.message);
        res.status(400).json({ error: "Error saving workout", details: err.message });
    }
});

// GET WORKOUTS
app.get('/workouts', async (req, res) => {
    try {
        const { userId } = req.query;
        const workouts = await Workout.find({ userId }).sort({ createdAt: -1 });
        res.json(workouts);
    } catch (err) {
        res.status(500).json({ error: "Error fetching workouts" });
    }
});

// --- START SERVER ---
const PORT = 3000;
app.listen(PORT, '0.0.0.0', () => {
    console.log(`Server Online: http://localhost:${PORT}`);
});